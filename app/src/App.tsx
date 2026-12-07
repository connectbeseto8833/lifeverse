import { BrowserRouter, Route, Routes } from 'react-router-dom'
import DiaryHome from './routes/DiaryHome'
import './i18n'

export default function App() {
  return (
    <BrowserRouter>
      <Routes>
        <Route path="/" element={<DiaryHome />} />
      </Routes>
    </BrowserRouter>
  )
}
