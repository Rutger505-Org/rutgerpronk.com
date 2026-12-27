"use server";

import { parseContactMessage } from "@/lib/contact";
import { mailer } from "@/lib/email";

const recipientEmail = process.env.RECIPIENT_EMAIL;

if (!recipientEmail) {
  throw new Error("RECIPIENT_EMAIL is not set");
}

// Anyone can call a server action directly, so the input is untrusted, and the
// return value reaches the browser: never return nodemailer's result, it
// contains the recipient address.
export async function sendEmail(input: unknown): Promise<{ ok: boolean }> {
  const { data, invalidFields } = parseContactMessage(input);
  if (!data) {
    console.warn("[contact] rejected invalid message", { invalidFields });
    return { ok: false };
  }

  const { name, email, message } = data;
  try {
    const { response } = await mailer.sendMail({
      from: { name: "rutgerpronk.com", address: email },
      to: recipientEmail,
      replyTo: { name, address: email },
      subject: `Message from ${name}`,
      text: `${message}\n\nReply to: ${email}`,
    });
    console.info("[contact] message sent", { response });
    return { ok: true };
  } catch (error) {
    // Not the error message: SMTP errors can quote the visitor's address.
    const { code, command, responseCode } = error as {
      code?: string;
      command?: string;
      responseCode?: number;
    };
    console.error("[contact] sending failed", { code, command, responseCode });
    return { ok: false };
  }
}
