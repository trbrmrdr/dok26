const fs = require("fs");
const path = require("path");

const SITE_URL = "https://dok26.tilda.ws";
const ROOT_DIR = path.resolve(__dirname, "..");
const SRC_DIR = path.join(ROOT_DIR, "src");
const GENERATED_DIR = path.join(SRC_DIR, "generated");
const ASSETS_DIR = path.join(SRC_DIR, "assets", "tilda");
const USER_AGENT = "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/123.0.0.0 Safari/537.36";

function ensureDir(dirPath) {
  fs.mkdirSync(dirPath, { recursive: true });
}

function normalizePagePath(url) {
  const parsed = new URL(url);
  const pathname = parsed.pathname.replace(/\/+$/, "");
  return pathname.length > 0 ? pathname : "/";
}

function pageSlug(pagePath) {
  return pagePath === "/" ? "home" : pagePath.replace(/^\/+/, "").replace(/[^\w.-]+/g, "-");
}

function normalizeUrl(url, baseUrl) {
  return new URL(url, baseUrl).toString();
}

function stripQuery(url) {
  const parsed = new URL(url);
  parsed.search = "";
  parsed.hash = "";
  return parsed.toString();
}

function sanitize(value) {
  return value
    .replace(/[^a-zA-Z0-9._-]+/g, "-")
    .replace(/-+/g, "-")
    .replace(/^-|-$/g, "");
}

function detectAssetKind(url) {
  const pathname = new URL(url).pathname.toLowerCase();
  if (pathname.endsWith(".css")) return "styles";
  if (pathname.endsWith(".woff") || pathname.endsWith(".woff2") || pathname.endsWith(".eot") || pathname.endsWith(".ttf") || pathname.endsWith(".otf")) return "fonts";
  if (pathname.endsWith(".png") || pathname.endsWith(".jpg") || pathname.endsWith(".jpeg") || pathname.endsWith(".gif") || pathname.endsWith(".webp") || pathname.endsWith(".svg") || pathname.endsWith(".ico")) return "images";
  if (pathname.endsWith(".js")) return "scripts";
  return "misc";
}

function localAssetWebPath(url) {
  const parsed = new URL(url);
  const kind = detectAssetKind(url);
  const nameParts = [
    sanitize(parsed.hostname),
    ...parsed.pathname
      .split("/")
      .filter(Boolean)
      .map((part) => sanitize(part)),
  ].filter(Boolean);
  const fileName = nameParts.join("-");
  return `/assets/tilda/${kind}/${fileName}`;
}

function localAssetFilePath(webPath) {
  return path.join(SRC_DIR, webPath.replace(/^\/assets\//, "assets/"));
}

async function fetchText(url) {
  const response = await fetch(url, {
    headers: {
      "user-agent": USER_AGENT,
    },
  });
  if (!response.ok) {
    throw new Error(`Failed to fetch ${url}: ${response.status} ${response.statusText}`);
  }
  return response.text();
}

async function fetchBuffer(url) {
  const response = await fetch(url, {
    headers: {
      "user-agent": USER_AGENT,
    },
  });
  if (!response.ok) {
    throw new Error(`Failed to fetch ${url}: ${response.status} ${response.statusText}`);
  }
  return Buffer.from(await response.arrayBuffer());
}

function extractInternalLinks(html) {
  const links = new Set();
  const regex = /href="(https:\/\/dok26\.tilda\.ws\/[^"]*)"/g;
  let match = regex.exec(html);
  while (match) {
    links.add(match[1]);
    match = regex.exec(html);
  }
  return [...links];
}

function extractStylesheetLinks(html) {
  const links = new Set();
  const regex = /<link[^>]+rel="stylesheet"[^>]+href="([^"]+)"/g;
  let match = regex.exec(html);
  while (match) {
    links.add(match[1]);
    match = regex.exec(html);
  }
  return [...links];
}

function extractAllRecordsMarkup(html) {
  const match = html.match(/<!--allrecords-->\s*(<div id="allrecords"[\s\S]*?)<!--\/allrecords-->/i);
  if (!match) {
    throw new Error("Unable to locate allrecords block");
  }

  return match[1]
    .replace(/<script[\s\S]*?<\/script>/gi, "")
    .replace(/\bt-animate\b/g, "")
    .replace(/\bt396__elem--anim-hidden\b/g, "")
    .replace(/\sdata-animate-[^=]+="[^"]*"/g, "")
    .replace(/\sdata-tilda-[^=]+="[^"]*"/g, "")
    .trim();
}

function rewriteImgTags(markup, urlMap) {
  return markup.replace(/<img\b[\s\S]*?>/gi, (tag) => {
    let rewritten = rewriteRemoteUrls(tag, urlMap);
    const dataOriginalMatch = rewritten.match(/data-original=['"]([^'"]+)['"]/i);
    if (dataOriginalMatch) {
      const srcValue = dataOriginalMatch[1];
      rewritten = rewritten.replace(/src=['"][^'"]+['"]/i, `src="${srcValue}"`);
    }
    return rewritten;
  });
}

function rewriteRemoteUrls(content, urlMap) {
  const orderedEntries = [...urlMap.entries()].sort((left, right) => right[0].length - left[0].length);
  let result = content;
  for (const [remote, local] of orderedEntries) {
    result = result.split(remote).join(local);
  }
  return result;
}

function rewriteInternalPageLinks(markup) {
  return markup.replace(/https:\/\/dok26\.tilda\.ws(\/[^"'\s<>]*)?/g, (_, pagePath = "/") => pagePath || "/");
}

function extractCssAssetUrls(css, cssUrl) {
  const assetUrls = new Set();
  const regex = /url\(([^)]+)\)/g;
  let match = regex.exec(css);
  while (match) {
    const rawValue = match[1].trim().replace(/^['"]|['"]$/g, "");
    if (rawValue.length === 0 || rawValue.startsWith("data:")) {
      match = regex.exec(css);
      continue;
    }
    assetUrls.add(normalizeUrl(rawValue, cssUrl));
    match = regex.exec(css);
  }
  return [...assetUrls];
}

function extractTitle(html) {
  const match = html.match(/<title>(.*?)<\/title>/i);
  return match ? match[1] : "Untitled";
}

function sortPages(pages) {
  return pages.sort((left, right) => {
    if (left.path === "/") return -1;
    if (right.path === "/") return 1;
    const leftNumber = Number(left.path.replace(/\//g, ""));
    const rightNumber = Number(right.path.replace(/\//g, ""));
    if (!Number.isNaN(leftNumber) && !Number.isNaN(rightNumber)) {
      return leftNumber - rightNumber;
    }
    return left.path.localeCompare(right.path);
  });
}

async function writeAsset(url, urlMap) {
  if (urlMap.has(url)) {
    return urlMap.get(url);
  }

  const localWebPath = localAssetWebPath(url);
  const localFilePath = localAssetFilePath(localWebPath);
  ensureDir(path.dirname(localFilePath));

  const buffer = await fetchBuffer(url);
  fs.writeFileSync(localFilePath, buffer);

  urlMap.set(url, localWebPath);
  urlMap.set(stripQuery(url), localWebPath);
  return localWebPath;
}

async function crawlPages() {
  const queue = [`${SITE_URL}/`];
  const seen = new Set();
  const pages = [];

  while (queue.length > 0) {
    const url = queue.shift();
    if (!url || seen.has(url)) {
      continue;
    }

    seen.add(url);
    const html = await fetchText(url);
    pages.push({
      url,
      path: normalizePagePath(url),
      title: extractTitle(html),
      html,
    });

    for (const nextUrl of extractInternalLinks(html)) {
      if (!seen.has(nextUrl)) {
        queue.push(nextUrl);
      }
    }
  }

  return sortPages(pages);
}

async function sync() {
  ensureDir(GENERATED_DIR);
  ensureDir(ASSETS_DIR);

  console.log("Syncing pages from", SITE_URL);
  const pages = await crawlPages();
  console.log(`Found ${pages.length} pages`);

  const urlMap = new Map();
  const styleLinks = new Set();

  for (const page of pages) {
    for (const styleUrl of extractStylesheetLinks(page.html)) {
      styleLinks.add(styleUrl);
    }
  }

  const processedStyles = [];
  for (const styleUrl of styleLinks) {
    const cssContent = await fetchText(styleUrl);
    const nestedAssets = extractCssAssetUrls(cssContent, styleUrl);
    for (const assetUrl of nestedAssets) {
      await writeAsset(assetUrl, urlMap);
    }

    const localStylePath = await writeAsset(styleUrl, urlMap);
    const localStyleFilePath = localAssetFilePath(localStylePath);
    const rewrittenCss = rewriteRemoteUrls(cssContent, urlMap);
    fs.writeFileSync(localStyleFilePath, rewrittenCss);
    processedStyles.push(localStylePath);
  }

  const manifestPages = [];

  for (const page of pages) {
    const markup = extractAllRecordsMarkup(page.html);

    const remoteAssets = new Set();
    const assetRegex = /https:\/\/static\.tildacdn\.pub\/[^"'\s>]+/g;
    let assetMatch = assetRegex.exec(markup);
    while (assetMatch) {
      remoteAssets.add(assetMatch[0]);
      assetMatch = assetRegex.exec(markup);
    }

    for (const assetUrl of remoteAssets) {
      await writeAsset(assetUrl, urlMap);
    }

    let localMarkup = markup;
    localMarkup = rewriteImgTags(localMarkup, urlMap);
    localMarkup = rewriteRemoteUrls(localMarkup, urlMap);
    localMarkup = rewriteInternalPageLinks(localMarkup);

    manifestPages.push({
      path: page.path,
      slug: pageSlug(page.path),
      title: page.title,
      sourceUrl: page.url,
      html: localMarkup,
    });
  }

  const manifest = {
    siteUrl: SITE_URL,
    generatedAt: new Date().toISOString(),
    styles: [...new Set(processedStyles)],
    pages: manifestPages,
  };

  const manifestPath = path.join(GENERATED_DIR, "tilda-manifest.json");
  fs.writeFileSync(manifestPath, `${JSON.stringify(manifest, null, 2)}\n`, "utf8");

  console.log(`Wrote manifest to ${manifestPath}`);
  console.log(`Downloaded ${urlMap.size / 2} unique resources`);
}

sync().catch((error) => {
  console.error(error);
  process.exitCode = 1;
});
