import { Box } from "@mui/material";

export const formatJsonText = (value: unknown): string => {
  if (value == null || value === "") {
    return "";
  }
  if (typeof value === "string") {
    try {
      return JSON.stringify(JSON.parse(value), null, 2);
    } catch {
      return value;
    }
  }
  try {
    return JSON.stringify(value, null, 2);
  } catch {
    return String(value);
  }
};

export const JsonBlock = ({ value }: { value: unknown }) => {
  return (
    <Box
      component="pre"
      sx={{
        bgcolor: "#111827",
        borderRadius: 1,
        color: "#e5e7eb",
        fontFamily:
          'ui-monospace, SFMono-Regular, Menlo, Monaco, Consolas, "Liberation Mono", "Courier New", monospace',
        fontSize: 12,
        lineHeight: 1.45,
        m: 0,
        maxHeight: 360,
        overflow: "auto",
        p: 1.5,
        whiteSpace: "pre-wrap",
        wordBreak: "break-word"
      }}
    >
      {formatJsonText(value)}
    </Box>
  );
};
