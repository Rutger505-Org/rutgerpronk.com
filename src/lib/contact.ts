export interface ContactMessage {
  name: string;
  email: string;
  message: string;
}

export type ContactField = keyof ContactMessage;

const EMAIL_PATTERN = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;

// Shared by the form and the server action. Each returns the key of the error
// text in `contact.form.validation`, or null when the value is valid.
export const CONTACT_VALIDATORS = {
  name: (value: string) => (value.trim() ? null : "name"),
  email: (value: string) => {
    if (!value.trim()) return "email";
    return EMAIL_PATTERN.test(value.trim()) ? null : "emailInvalid";
  },
  message: (value: string) => (value.trim() ? null : "message"),
} as const satisfies Record<ContactField, (value: string) => string | null>;

const FIELDS = Object.keys(CONTACT_VALIDATORS) as ContactField[];

type ParsedContact =
  | { data: ContactMessage; invalidFields?: never }
  | { data?: never; invalidFields: ContactField[] };

export function parseContactMessage(input: unknown): ParsedContact {
  const raw = (input ?? {}) as Partial<Record<ContactField, unknown>>;
  const read = (field: ContactField) => {
    const value = raw[field];
    return typeof value === "string" ? value.trim() : "";
  };

  const data = {
    name: read("name"),
    email: read("email"),
    message: read("message"),
  };
  const invalidFields = FIELDS.filter((f) => CONTACT_VALIDATORS[f](data[f]));

  return invalidFields.length > 0 ? { invalidFields } : { data };
}
