const { initializeApp } = require("firebase-admin/app");
const { getAuth } = require("firebase-admin/auth");
const { getFirestore } = require("firebase-admin/firestore");
const { logger } = require("firebase-functions");
const { defineSecret, defineString } = require("firebase-functions/params");
const { onCall } = require("firebase-functions/v2/https");
const { createEmailOtpHandler } = require("./email-otp");

initializeApp();

const signingKey = defineSecret("EMAIL_OTP_SIGNING_KEY");
const resendApiKey = defineSecret("RESEND_API_KEY");
const sender = defineString("EMAIL_OTP_FROM", {
  description: "ParcelGo sender on a domain verified by Resend",
});

async function deliverCode(email, code, deliveryId) {
  const response = await fetch("https://api.resend.com/emails", {
    method: "POST",
    headers: {
      Authorization: `Bearer ${resendApiKey.value()}`,
      "Content-Type": "application/json",
      "Idempotency-Key": deliveryId,
    },
    body: JSON.stringify({
      from: sender.value(),
      to: [email],
      subject: "Your ParcelGo verification code",
      text: `Your ParcelGo verification code is ${code}. It expires in 10 minutes. If you did not request this code, you can ignore this email.`,
    }),
    signal: AbortSignal.timeout(10_000),
  });
  if (!response.ok) {
    logger.warn("Email provider rejected a verification email", {
      status: response.status,
    });
    throw new Error("Email delivery failed");
  }
}

exports.emailOtp = onCall(
  { region: "us-central1", secrets: [signingKey, resendApiKey] },
  (request) =>
    createEmailOtpHandler({
      db: getFirestore(),
      auth: getAuth(),
      signingKey: signingKey.value(),
      deliverCode,
    })(request),
);
