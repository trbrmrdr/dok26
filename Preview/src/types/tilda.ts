export type TildaManifestPage = {
  path: string;
  slug: string;
  title: string;
  sourceUrl: string;
  html: string;
};

export type TildaManifest = {
  siteUrl: string;
  generatedAt: string;
  styles: string[];
  pages: TildaManifestPage[];
};

