const assert = require("node:assert/strict");
const { test } = require("node:test");
const { createEmailOtpHandler } = require("./email-otp");

const email = "Parcel+test@example.com";
const password = "Password123";
const minute = 60_000;

function fixture() {
  const documents = new Map();
  let transactionQueue = Promise.resolve();
  let time = 1_000_000;
  const db = {
    collection: (name) => ({ doc: (id) => `${name}/${id}` }),
    runTransaction(callback) {
      const transaction = transactionQueue.then(async () => {
        const updates = new Map();
        const result = await callback({
          get: async (ref) => ({ data: () => documents.get(ref) }),
          set: (ref, value) => updates.set(ref, value),
          update: (ref, value) => updates.set(ref, { ...documents.get(ref), ...value }),
        });
        for (const [ref, value] of updates) documents.set(ref, value);
        return result;
      });
      transactionQueue = transaction.catch(() => {});
      return transaction;
    },
  };
  const users = new Map();
  function authError(code) {
    return Object.assign(new Error(code), { code });
  }
  const auth = {
    async getUser(uid) {
      if (!users.has(uid)) throw authError("auth/user-not-found");
      return users.get(uid);
    },
    async getUserByEmail(address) {
      const user = [...users.values()].find(
        (user) => user.email.toLowerCase() === address.toLowerCase(),
      );
      if (!user) throw authError("auth/user-not-found");
      return user;
    },
    async createUser(user) {
      if (users.has(user.uid)) throw authError("auth/uid-already-exists");
      users.set(user.uid, user);
    },
    async updateUser(uid, update) {
      users.set(uid, { ...await auth.getUser(uid), ...update });
    },
  };
  const sent = [];
  const deliverCode = async (to, code) => sent.push({ to, code });
  let delivery = deliverCode;
  const handler = createEmailOtpHandler({
    db,
    auth,
    signingKey: "unit-test-key",
    now: () => time,
    deliverCode: (...args) => delivery(...args),
  });
  return {
    sent,
    users,
    setDelivery: (send) => { delivery = send; },
    advance: (milliseconds) => { time += milliseconds; },
    start: (address = email, caller) => handler({
      data: { action: "start", email: address },
      auth: caller,
    }),
    resend: ({ challengeId }) => handler({
      data: { action: "resend", email, challengeId },
    }),
    verify: ({ challengeId }, code, caller) => handler({
      data: { action: "verify", email, challengeId, code, password },
      auth: caller,
    }),
  };
}

function differentCode(code) {
  return code === "000000" ? "000001" : "000000";
}

test("signup creates a verified account only after the code is accepted", async () => {
  const { start, verify, sent, users } = fixture();
  const challenge = await start();
  assert.equal(challenge.resendsRemaining, 3);
  assert.equal(sent[0].to, email);
  assert.match(sent[0].code, /^[0-9]{6}$/);
  assert.equal(users.size, 0);

  await assert.rejects(verify(challenge, differentCode(sent[0].code)), /code is wrong/);
  assert.equal(users.size, 0);
  assert.deepEqual(await verify(challenge, sent[0].code), { verified: true });
  const user = users.get(challenge.challengeId);
  assert.equal(user.email, email);
  assert.equal(user.emailVerified, true);

  // Retrying the successful request must not create a replacement account.
  users.delete(challenge.challengeId);
  await verify(challenge, sent[0].code);
  assert.equal(users.size, 0);
});

test("concurrent sends and restarting signup cannot bypass the three-resend limit", async () => {
  const { start, resend, verify, advance, sent } = fixture();
  const challenge = await start();
  await assert.rejects(resend(challenge), /Wait a minute/);

  advance(minute);
  const attempts = await Promise.allSettled([resend(challenge), resend(challenge)]);
  assert.equal(attempts.filter((result) => result.status === "fulfilled").length, 1);
  assert.equal(sent.length, 2);
  for (let remaining = 1; remaining >= 0; remaining--) {
    advance(minute);
    assert.equal((await resend(challenge)).resendsRemaining, remaining);
  }
  advance(minute);
  await assert.rejects(resend(challenge), /used all 3 resends/);
  assert.equal((await start(email.toLowerCase())).resendsRemaining, 0);
  assert.equal(sent.length, 4);
  for (const previous of sent.slice(0, -1)) {
    await assert.rejects(verify(challenge, previous.code), /code is wrong/);
  }
  await verify(challenge, sent.at(-1).code);
});

test("a failed resend preserves the prior code and the resend allowance", async () => {
  const { start, resend, verify, advance, sent, setDelivery } = fixture();
  const challenge = await start();
  advance(minute);
  setDelivery(async () => { throw new Error("mail unavailable"); });
  await assert.rejects(resend(challenge), /Could not send the code/);
  assert.equal((await start()).resendsRemaining, 3);
  await verify(challenge, sent[0].code);
});

test("codes expire and wrong guesses are limited", async () => {
  const { start, resend, verify, advance, sent } = fixture();
  const challenge = await start();
  const wrong = differentCode(sent[0].code);
  for (let attempt = 0; attempt < 5; attempt++) {
    await assert.rejects(verify(challenge, wrong), /code is wrong/);
  }
  await assert.rejects(verify(challenge, sent[0].code), /Too many guesses/);

  advance(minute);
  await resend(challenge);
  advance(10 * minute);
  await assert.rejects(verify(challenge, sent[1].code), /code expired/);

  advance(20 * minute);
  const restarted = await start();
  assert.notEqual(restarted.challengeId, challenge.challengeId);
  assert.equal(restarted.resendsRemaining, 3);
});

test("an existing unverified account uses the same OTP flow", async () => {
  const { users, sent, start, verify } = fixture();
  const caller = { uid: "existing-user" };
  users.set(caller.uid, { uid: caller.uid, email, emailVerified: false });

  await assert.rejects(start(), /already registered/);
  await assert.rejects(start("other@example.com", caller), /sign in again/);
  const challenge = await start(email, caller);
  await assert.rejects(verify(challenge, sent[0].code), /session expired/);
  await verify(challenge, sent[0].code, caller);
  assert.equal(users.get(caller.uid).emailVerified, true);
  assert.equal(users.size, 1);
});
