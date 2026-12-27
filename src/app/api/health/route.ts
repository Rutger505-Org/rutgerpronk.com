export const dynamic = "force-dynamic";

/** Readiness probe (deploy/main.tf). */
export async function GET() {
  try {
    // Loading the contact action checks the mail env vars. Imported here
    // because they don't exist yet while the image is built.
    await import("@/app/[locale]/actions");
    return Response.json({ status: "ok" });
  } catch (error) {
    console.error("[health] contact form is not configured", error);
    return Response.json({ status: "error" }, { status: 503 });
  }
}
