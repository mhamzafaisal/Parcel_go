const { createHmac, randomInt, randomUUID, timingSafeEqual } = require("node:crypto");
const { HttpsError } = require("firebase-functions/v2/https");

const minute = 60_000;
const codeLifetime = 10 * minute;
const sessionLifetime = 30 * minute;
const resendCooldown = minute;
const sendLease = 45_000;
const maxSends = 4;
const maxAttempts = 5;
const emailPattern = /^[a-z0-9.!#$%&'*+/=?^_`{|}~-]+@[a-z0-9-]+(?:\.[a-z0-9-]+)*\.[a-z0-9-]{2,}$/i;

function formatSession(session, now) {
  return {
    challengeId: session.id,
    resendsRemaining: maxSends - session.sentCount,
    resendAfterSeconds: Math.max(0, Math.ceil((session.nextSendAt - now) / 1000)),
    restartAfterSeconds: Math.max(0, Math.ceil((session.restartAt - now) / 1000)),
  };
}

function windowExpired() {
  return new HttpsError("failed-precondition", "This verification session expired. Request a new code.");
}

function createEmailOtpHandler({ db, auth, signingKey, deliverCode, now = Date.now }) {
  function digest(value) {
    return createHmac("sha256", signingKey).update(value).digest("hex");
  }

  function hashCode(id, code) {
    return digest(`code:${id}:${code}`);
  }

  async function findAccount(email) {
    try {
      return await auth.getUserByEmail(email);
    } catch (error) {
      if (error.code !== "auth/user-not-found") throw error;
      return null;
    }
  }

  async function send(ref, email, accountUid, challengeId) {
    const delivery = await db.runTransaction(async (tx) => {
      const saved = (await tx.get(ref)).data();
      const currentTime = now();
      const active = saved?.restartAt > currentTime ? saved : null;

      if (challengeId && (active?.id !== challengeId || active.accountUid !== accountUid)) {
        throw windowExpired();
      }
      if (!challengeId && active?.accountUid === accountUid && active.codeHash) {
        return { session: active };
      }
      if (saved?.pending?.until > currentTime) {
        throw new HttpsError("aborted", "A code is being sent. Please try again in a moment.");
      }
      if (active?.accepted && active.accountUid === accountUid) {
        throw new HttpsError("failed-precondition", "Use the code you already entered to continue.");
      }
      if (active?.sentCount >= maxSends) {
        throw new HttpsError("resource-exhausted", "You've used all 3 resends. Try again later.");
      }
      if (active?.nextSendAt > currentTime) {
        throw new HttpsError("resource-exhausted", "Wait a minute between requests for a new code.");
      }

      const session = active?.accountUid === accountUid ? active : {
        id: randomUUID(),
        accountUid,
        sentCount: active?.sentCount ?? 0,
        restartAt: active?.restartAt ?? currentTime + sessionLifetime,
      };
      const pending = { id: randomUUID(), until: currentTime + sendLease };
      const sentCodeHashes = session.sentCodeHashes ?? [];
      let code;
      let codeHash;
      do {
        code = String(randomInt(1_000_000)).padStart(6, "0");
        codeHash = hashCode(session.id, code);
      } while (sentCodeHashes.includes(codeHash));

      tx.set(ref, {
        ...session,
        pending,
        deleteAt: new Date(Math.max(session.restartAt, pending.until)),
      });
      return { id: pending.id, code, codeHash };
    });

    if (delivery.session) return formatSession(delivery.session, now());
    try {
      await deliverCode(email, delivery.code, delivery.id);
    } catch {
      await db.runTransaction(async (tx) => {
        const session = (await tx.get(ref)).data();
        if (session?.pending?.id === delivery.id) tx.update(ref, { pending: null });
      });
      throw new HttpsError("unavailable", "Could not send the code. Please try again.");
    }

    return db.runTransaction(async (tx) => {
      const session = (await tx.get(ref)).data();
      if (session?.pending?.id !== delivery.id) {
        throw new HttpsError("aborted", "Please request another code.");
      }
      const sentAt = now();
      const codeExpiresAt = sentAt + codeLifetime;
      const restartAt = Math.max(session.restartAt, codeExpiresAt);
      const updated = {
        sentCount: session.sentCount + 1,
        codeHash: delivery.codeHash,
        sentCodeHashes: [...(session.sentCodeHashes ?? []), delivery.codeHash],
        codeExpiresAt,
        restartAt,
        nextSendAt: sentAt + resendCooldown,
        attemptsRemaining: maxAttempts,
        accepted: false,
        pending: null,
        deleteAt: new Date(restartAt),
      };
      tx.update(ref, updated);
      return formatSession({ ...session, ...updated }, sentAt);
    });
  }

  async function verify(ref, accountUid, challengeId, code) {
    const result = await db.runTransaction(async (tx) => {
      const session = (await tx.get(ref)).data();
      const currentTime = now();
      if (session?.id !== challengeId || session.accountUid !== accountUid ||
          session.restartAt <= currentTime) {
        return windowExpired();
      }
      if (session.pending?.until > currentTime) {
        return new HttpsError("aborted", "A new code is being sent. Try again in a moment.");
      }
      if (!session.codeHash || session.codeExpiresAt <= currentTime) {
        return new HttpsError("failed-precondition", "The code expired. Please request a new one.");
      }
      if (session.attemptsRemaining === 0) {
        return new HttpsError("resource-exhausted", "Too many guesses. Please request a new code.");
      }

      const expected = Buffer.from(session.codeHash, "hex");
      const entered = Buffer.from(hashCode(challengeId, code), "hex");
      if (!timingSafeEqual(expected, entered)) {
        tx.update(ref, { attemptsRemaining: session.attemptsRemaining - 1 });
        return new HttpsError("invalid-argument", "The code is wrong. Check your email and try again.");
      }
      // A retry can finish creating the same account if the first request lost its response.
      if (!session.accepted) tx.update(ref, { accepted: true });
      return session.completed === true;
    });
    if (result instanceof HttpsError) throw result;
    return result;
  }

  async function createAccount(email, password, uid) {
    try {
      await auth.createUser({ email, password, uid, emailVerified: true });
    } catch (error) {
      if (error.code === "auth/email-already-exists" || error.code === "auth/uid-already-exists") {
        const account = await findAccount(email);
        if (account?.uid === uid && account.emailVerified && !account.disabled) return;
        throw new HttpsError("already-exists", "This email is already registered. Try logging in.");
      }
      throw error;
    }
  }

  return async ({ data, auth: caller }) => {
    const action = data?.action;
    const email = typeof data?.email === "string" ? data.email.trim() : "";
    const challengeId = data?.challengeId;
    if (!["start", "resend", "verify"].includes(action) ||
        email.length > 254 || !emailPattern.test(email) ||
        (action !== "start" && (typeof challengeId !== "string" || !/^[0-9a-f-]{36}$/.test(challengeId)))) {
      throw new HttpsError("invalid-argument", "Enter a valid email address and request a verification code.");
    }
    const keyEmail = email.toLowerCase();
    const accountUid = caller?.uid ?? null;
    const ref = db.collection("emailOtpChallenges").doc(digest(`email:${keyEmail}`));

    if (accountUid) {
      const account = await auth.getUser(accountUid);
      if (account.disabled || account.email?.toLowerCase() !== keyEmail) {
        throw new HttpsError("permission-denied", "Please sign in again to verify this email.");
      }
    }

    if (action === "start") {
      if (!accountUid && await findAccount(email)) {
        throw new HttpsError("already-exists", "This email is already registered. Try logging in.");
      }
      return send(ref, email, accountUid);
    }
    if (action === "resend") return send(ref, email, accountUid, challengeId);

    const { code, password } = data;
    if (typeof code !== "string" || !/^[0-9]{6}$/.test(code)) {
      throw new HttpsError("invalid-argument", "Enter the 6-digit code from your email.");
    }
    if (!accountUid && (typeof password !== "string" || password.length < 8 ||
        password.length > 4096 || !/[a-z]/i.test(password) || !/[0-9]/.test(password))) {
      throw new HttpsError("invalid-argument", "Choose a password with at least 8 characters, including letters and numbers.");
    }

    const completed = await verify(ref, accountUid, challengeId, code);
    if (!completed) {
      if (accountUid) {
        // Bind the verified flag to the address that received the code.
        await auth.updateUser(accountUid, { email, emailVerified: true });
      } else {
        await createAccount(email, password, challengeId);
      }
      await db.runTransaction(async (tx) => {
        const session = (await tx.get(ref)).data();
        if (session?.id === challengeId) tx.update(ref, { completed: true });
      });
    }
    return { verified: true };
  };
}

module.exports = { createEmailOtpHandler };
