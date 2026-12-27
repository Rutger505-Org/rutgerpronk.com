import { NextConfig } from "next";
import createNextIntlPlugin from "next-intl/plugin";
import { NAV_ITEMS } from "./src/components/header/navItems";
import { routing } from "./src/i18n/routing";

const HOME = `/${routing.defaultLocale}`;
const SECTION = `:section(${NAV_ITEMS.join("|")})`;
const LOCALE = `:locale(${routing.locales.join("|")})`;

const nextConfig: NextConfig = {
  output: "standalone",
  // The nav labels ("./work", "./stack", …) look like URLs to crawlers;
  // send those to the matching section instead of a 404.
  async redirects() {
    return [
      // Permanent so Google treats /en as canonical, not /.
      { source: "/", destination: HOME, permanent: true },
      {
        source: `/${SECTION}`,
        destination: `${HOME}#:section`,
        permanent: true,
      },
      {
        source: `/${LOCALE}/${SECTION}`,
        destination: "/:locale#:section",
        permanent: true,
      },
    ];
  },
  async headers() {
    return [
      {
        source: "/:path*",
        headers: [
          { key: "Strict-Transport-Security", value: "max-age=31536000" },
        ],
      },
    ];
  },
};

const withNextIntl = createNextIntlPlugin();
export default withNextIntl(nextConfig);
