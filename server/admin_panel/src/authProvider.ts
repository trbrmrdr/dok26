import { AuthProvider } from "react-admin";

const TOKEN_KEY = "watch_guard_admin_basic_auth";

export const authProvider: AuthProvider = {
  login: async ({ username, password }) => {
    if (!username || !password) {
      throw new Error("Введите логин и пароль");
    }
    const token = btoa(`${username}:${password}`);
    localStorage.setItem(TOKEN_KEY, token);
  },
  logout: async () => {
    localStorage.removeItem(TOKEN_KEY);
  },
  checkAuth: async () => {
    if (!localStorage.getItem(TOKEN_KEY)) {
      throw new Error("Not authenticated");
    }
  },
  checkError: async (error) => {
    if (error?.status === 401 || error?.status === 403) {
      localStorage.removeItem(TOKEN_KEY);
      throw new Error("Unauthorized");
    }
  },
  getPermissions: async () => undefined
};

export const getAdminBasicToken = (): string | null => {
  return localStorage.getItem(TOKEN_KEY);
};
