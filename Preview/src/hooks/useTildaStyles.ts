import { useEffect } from "react";

const STYLE_ATTR = "data-tilda-preview-style";

export function useTildaStyles(styleUrls: string[]) {
  useEffect(() => {
    for (const href of styleUrls) {
      if (document.head.querySelector(`link[${STYLE_ATTR}="${href}"]`)) {
        continue;
      }

      const link = document.createElement("link");
      link.rel = "stylesheet";
      link.href = href;
      link.setAttribute(STYLE_ATTR, href);
      document.head.appendChild(link);
    }
  }, [styleUrls]);
}

