import React, { useEffect, useRef } from "react";
import { useNavigate } from "react-router-dom";
import { TildaManifestPage } from "../types/tilda";

type TildaPageProps = {
  page: TildaManifestPage;
  siteUrl: string;
};

export default function TildaPage({ page, siteUrl }: TildaPageProps) {
  const containerRef = useRef<HTMLDivElement | null>(null);
  const navigate = useNavigate();

  useEffect(() => {
    document.title = `${page.title} | dok26 Preview`;
  }, [page.title]);

  useEffect(() => {
    const container = containerRef.current;
    if (!container) {
      return undefined;
    }

    const handleClick = (event: MouseEvent) => {
      const target = event.target as HTMLElement | null;
      const anchor = target?.closest("a");
      if (!anchor) {
        return;
      }

      const href = anchor.getAttribute("href");
      if (!href || href.startsWith("#")) {
        return;
      }

      const nextUrl = new URL(href, siteUrl);
      if (nextUrl.origin !== window.location.origin && nextUrl.origin !== new URL(siteUrl).origin) {
        return;
      }

      event.preventDefault();
      navigate(`${nextUrl.pathname}${nextUrl.search}${nextUrl.hash}`);
      window.scrollTo({ top: 0, behavior: "auto" });
    };

    const handleSubmit = (event: Event) => {
      event.preventDefault();
    };

    container.addEventListener("click", handleClick);
    container.addEventListener("submit", handleSubmit, true);

    return () => {
      container.removeEventListener("click", handleClick);
      container.removeEventListener("submit", handleSubmit, true);
    };
  }, [navigate, page.path, siteUrl]);

  return (
    <main className="preview-app">
      <div
        ref={containerRef}
        className="preview-page"
        data-page-path={page.path}
        dangerouslySetInnerHTML={{ __html: page.html }}
      />
    </main>
  );
}

