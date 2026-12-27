# rutgerpronk.com

Rutger's portfolio (single page, en + nl). Based on Rutger505-Org/nextjs-template: same CI/K3s deploy, branch/PR rules and pitfalls, see that repo's AGENTS.md. **No DB, auth, tRPC or `src/env.ts`**; Tailwind v3 (`tailwind.config.ts`). This file = where and how to change the site.

## Commands

```bash
bun run --silent lint          # 0 warnings allowed (CI)
bun run --silent typecheck     # tsc (CI)
bunx eslint src/components/Hero.tsx   # one file
cp .env.example .env && bun run dev   # dummy values are fine
diff <(jq -r 'paths|join(".")' messages/en.json) <(jq -r 'paths|join(".")' messages/nl.json)   # must be empty
```

- No tests: check `/en` and `/nl` on the dev server, desktop and phone width.

## Map

- `src/app/[locale]/page.tsx`: section order (Hero, About, Work, Stack, Experience, Contact). `layout.tsx`: metadata, fonts, `<html>`. `not-found.tsx`, `opengraph-image.tsx` (generated OG image), `actions.ts` `sendEmail`.
- `src/app/api/health/route.ts`: readiness probe (`deploy/main.tf`), checks the mail env vars.
- `src/app/robots.ts`, `src/app/sitemap.ts`; `src/components/PersonJsonLd.tsx`: structured data.
- Content data, `src/lib/`:
  - `projects.ts` `PROJECTS`: `key`, `link`, `linkKind`, `tags`, `slides` (`captionKey` + imported image).
  - `stack.ts` `TOOLS` (`projects` = keys from `PROJECTS`), `LAYERS`, `DEFAULT_TOOL`.
  - `experience.ts` `CAREER_LOG`. `site.ts`: `SITE_URL`, `EMAIL`, `SOCIAL_LINKS`, `SKILLS`.
  - `contact.ts`: contact form validation, shared by form and server action. `email.ts`: `mailer` (Gmail SMTP).
- Text: `messages/en.json` + `messages/nl.json`, one namespace per section (`header`, `hero`, `about`, `work`, `stack`, `experience`, `contact`, `footer`, `metadata`, `notFound`).
- `src/components/`: `Hero.tsx`, `About.tsx`, `Footer.tsx`; `header/` (`navItems.ts` `NAV_ITEMS`, `MobileNav`, `LocaleSwitcher`); `work/` (`ProjectList`, `Gallery`); `stack/` (`StackJson`, `ToolPanel`); `experience/`; `contact/` (`ContactForm`); `PortfolioContext.tsx` (`usePortfolio`).
- `src/i18n/`: `routing.ts`, `request.ts`, `navigation.ts`; `src/proxy.ts`: locale middleware. `next.config.ts`: redirects, HSTS.
- `public/projects/<project>/`: screenshots (webp). `src/fonts/`: self-hosted fonts. `public/llms.txt`: site summary for LLMs.

## Data flow

- Section = data from `src/lib/*.ts` + text by key from `messages/<locale>.json` (`work.projects.<key>`, `stack.tools.<id>`, `experience.entries.<key>`).
- `PortfolioProvider` wraps Work and Stack: selected project, slide and tool are shared, so picking a project in the tool panel changes the gallery.
- Contact: `ContactForm` (react-hook-form) → server action `sendEmail` → `mailer` → `RECIPIENT_EMAIL`.

## Recipes

- **Copy change**: both `messages/*.json`; key check above. Meaningful change → also `public/llms.txt`.
- **Project**: webp screenshots in `public/projects/<key>/` → imports + entry in `PROJECTS` → `work.projects.<key>` (`title`, `text`, `captions`) in both languages → its tools in `TOOLS` → `llms.txt`.
- **Screenshot**: file + import + slide in `projects.ts` + `captions.<captionKey>` in both languages.
- **Tool**: `TOOLS` entry + `stack.tools.<id>` in both languages.
- **Job/education entry**: `CAREER_LOG` + `experience.entries.<key>` in both languages.
- **Section**: component → `page.tsx` → namespace in both messages files → `NAV_ITEMS` + `header` text if it needs a link (`next.config.ts` derives the section redirects from `NAV_ITEMS`).
- **SEO**: metadata in `layout.tsx` + `metadata` namespace, `opengraph-image.tsx`, `PersonJsonLd.tsx`, `sitemap.ts`, redirects in `next.config.ts`.
- **Colours/type**: `tailwind.config.ts` + `src/app/[locale]/globals.css`.

## Rules

- Keep `en.json` and `nl.json` in sync.
- `localeDetection` and `alternateLinks` are off on purpose, `/` → `/en` is a permanent redirect (canonical/hreflang, see comments in `src/i18n/routing.ts`).
- Fonts stay self-hosted via `next/font/local` (Google Fonts fetch broke CI builds); keep the OFL license files.
- Files or symbols moved/renamed: update Map/Recipes here in the same PR.

## Pitfalls

- Prod `https://rutgerpronk.com`, previews `https://pr-<N>.rutgerpronk.com`, namespace prefix `portfolio` (`APPLICATION_NAME`).
- Env `GMAIL_USER`, `GMAIL_APP_PASSWORD`, `RECIPIENT_EMAIL` (repo vars `DEPLOYMENT_GMAIL_USER`, `DEPLOYMENT_RECIPIENT_EMAIL`, secret `DEPLOYMENT_GMAIL_APP_PASSWORD`). Missing → `/api/health` stays 503 and the deploy times out (previous pod keeps serving); see pod logs.
- Don't `Disallow` previews in `robots.ts`: crawlers must be able to read their noindex header.
- `act/*.example` event files are from the old tag-based deploy; prod now deploys on push to main.
