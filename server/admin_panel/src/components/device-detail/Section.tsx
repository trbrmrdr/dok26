import type { ReactNode } from "react";
import { Paper, Typography } from "@mui/material";

export const Section = ({
  children,
  title
}: {
  children: ReactNode;
  title: string;
}) => (
  <Paper variant="outlined" sx={{ borderRadius: 1, p: 2 }}>
    <Typography component="h2" sx={{ fontSize: 18, fontWeight: 700, mb: 1.5 }}>
      {title}
    </Typography>
    {children}
  </Paper>
);
