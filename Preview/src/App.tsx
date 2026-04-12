import React, { useEffect } from "react";
import { BrowserRouter, Navigate, Route, Routes, useLocation } from "react-router-dom";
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

export default function App() {
  return (
    <BrowserRouter>
      <ScrollToTop />
      <Routes>
        <Route path="/" element={<HomeScreen />} />
        <Route
          path="/1"
          element={
            <ConsentScreen
              branch="control"
              nextTo="/3"
              title="Ветка контроля"
              subtitle="Человек с устройством соглашается на передачу базовых vitals, статуса устройства и экстренной геолокации."
            />
          }
        />
        <Route
          path="/2"
          element={
            <ConsentScreen
              branch="trust"
              nextTo="/4"
              title="Ветка доверия"
              subtitle="Доверенное лицо получает доступ только к тем данным, которые нужны для наблюдения и реакции на тревогу."
            />
          }
        />
        <Route
          path="/3"
          element={
            <SetupScreen
              branch="control"
              nextTo="/5"
              title="Подключение носимого устройства"
              subtitle="Точка входа для будущего mobile bridge: часы, телефон и сервер уже мыслится как единая цепочка."
            />
          }
        />
        <Route
          path="/4"
          element={
            <SetupScreen
              branch="trust"
              nextTo="/6"
              title="Подключение доверенного лица"
              subtitle="Родитель, врач или опекун получает прозрачные уровни доступа и только нужные уведомления."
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
    </BrowserRouter>
  );
}

