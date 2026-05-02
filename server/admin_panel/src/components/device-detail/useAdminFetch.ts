import { useEffect, useState } from "react";
import { useNotify } from "react-admin";
import { adminHttpClient } from "../../utils/adminApi";

export const useAdminFetch = <T,>(url: string | null) => {
  const notify = useNotify();
  const [data, setData] = useState<T | null>(null);
  const [isLoading, setIsLoading] = useState(Boolean(url));
  const [error, setError] = useState<string | null>(null);

  useEffect(() => {
    if (!url) {
      setData(null);
      setIsLoading(false);
      return;
    }

    let active = true;
    setIsLoading(true);
    setError(null);
    setData(null);

    adminHttpClient(url)
      .then(({ json }) => {
        if (active) {
          setData(json as T);
        }
      })
      .catch((loadError) => {
        if (!active) {
          return;
        }
        const message = loadError?.message || "Failed to load data";
        setError(message);
        notify(message, { type: "warning" });
      })
      .finally(() => {
        if (active) {
          setIsLoading(false);
        }
      });

    return () => {
      active = false;
    };
  }, [notify, url]);

  return { data, isLoading, error };
};
