import React, { useEffect } from "react";
import { BrowserRouter, Navigate, Route, Routes, useLocation } from "react-router-dom";
import { AppStateProvider } from "./state/AppState";
import {
  ConsentScreen,
  HomeScreen,
  MedicalCardScreen,
  MonitorScreen,
  ProfileScreen,
  SetupScreen,
  SosScreen,
  WardsScreen,
} from "./screens/FlowScreens";

function ScrollToTop() {
  const location = useLocation();

  useEffect(() => {
    window.scrollTo({ top: 0, behavior: "auto" });
  }, [location.pathname]);

  return null;
}

function AppRoutes() {
  return (
    <>
      <ScrollToTop />
      <Routes>
        <Route path="/" element={<HomeScreen />} />
        <Route
          path="/1"
          element={
            <ConsentScreen
              branch="control"
              nextTo="/3"
              title="Регистрация носителя устройства"
              subtitle="Здесь начинается цепочка часы → телефон → сервер → доверенное лицо."
            />
          }
        />
        <Route
          path="/2"
          element={
            <ConsentScreen
              branch="trust"
              nextTo="/4"
              title="Регистрация доверенного лица"
              subtitle="Родитель, врач или опекун получает только нужный набор данных и сигналов."
            />
          }
        />
        <Route
          path="/3"
          element={
            <SetupScreen
              branch="control"
              nextTo="/5"
              title="Профиль носителя и устройство"
              subtitle="Тестовые поля уже заполнены и реально сохраняются в mock-state."
            />
          }
        />
        <Route
          path="/4"
          element={
            <SetupScreen
              branch="trust"
              nextTo="/6"
              title="Настройка доверенного доступа"
              subtitle="Права, каналы уведомлений и базовые разрешения уже работают как часть app-flow."
            />
          }
        />
        <Route path="/5" element={<SosScreen />} />
        <Route path="/6" element={<WardsScreen />} />
        <Route path="/7" element={<MonitorScreen />} />
        <Route path="/8" element={<MedicalCardScreen />} />
        <Route path="/9" element={<ProfileScreen />} />
        <Route path="*" element={<Navigate to="/" replace />} />
      </Routes>
    </>
  );
}

export default function App() {
  return (
    <AppStateProvider>
      <BrowserRouter>
        <AppRoutes />
      </BrowserRouter>
    </AppStateProvider>
  );
}
