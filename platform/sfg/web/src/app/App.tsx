import { Navigate, Route, Routes } from "react-router-dom";
import { Register } from "../routes/Register";

export function App() {
  return <Routes>
    <Route path="/" element={<Register />} />
    <Route path="*" element={<Navigate to="/" replace />} />
  </Routes>;
}
