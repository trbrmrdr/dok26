import { Admin, Resource } from "react-admin";
import { authProvider } from "./authProvider";
import { AdminLayout } from "./components/AdminLayout";
import { dataProvider } from "./dataProvider";
import { resources } from "./resources";

const App = () => {
  return (
    <Admin dataProvider={dataProvider} authProvider={authProvider} layout={AdminLayout}>
      {resources.map((resource) => (
        <Resource
          key={resource.name}
          name={resource.name}
          list={resource.list}
          edit={resource.edit}
          create={resource.create}
          show={resource.show}
          options={{ label: resource.label }}
        />
      ))}
    </Admin>
  );
};

export default App;
