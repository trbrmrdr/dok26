import { Box, Divider, Typography } from "@mui/material";
import { Layout, Menu } from "react-admin";
import type { LayoutProps, MenuProps } from "react-admin";
import { dataResources, managementResources } from "../resources";

const MenuSection = ({ title }: { title: string }) => {
  return (
    <Box sx={{ px: 2, pb: 0.5, pt: 1.5 }}>
      <Typography
        color="text.secondary"
        sx={{ fontSize: 12, fontWeight: 700, letterSpacing: 0, textTransform: "uppercase" }}
      >
        {title}
      </Typography>
    </Box>
  );
};

const AdminMenu = (props: MenuProps) => {
  return (
    <Menu {...props}>
      <MenuSection title="Управление" />
      {managementResources.map((resource) => (
        <Menu.ResourceItem key={resource.name} name={resource.name} />
      ))}

      <Divider sx={{ my: 1 }} />

      <MenuSection title="Логи / данные" />
      {dataResources.map((resource) => (
        <Menu.ResourceItem key={resource.name} name={resource.name} />
      ))}
    </Menu>
  );
};

export const AdminLayout = (props: LayoutProps) => {
  return <Layout {...props} menu={AdminMenu} />;
};
