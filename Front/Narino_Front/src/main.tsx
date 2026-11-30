import React from 'react'
import ReactDOM from 'react-dom/client'
import { QueryClient, QueryClientProvider } from '@tanstack/react-query'
import { Toaster } from 'sonner'
import App from './App'
import './index.css'
import { prefetchCurrentRoute } from './utils/prefetchRoute'

const queryClient = new QueryClient({
  defaultOptions: {
    queries: {
      staleTime: 1000 * 60 * 5, // 5 minutos
      retry: 1,
      refetchOnWindowFocus: false,
    },
    mutations: {
      retry: 0,
    },
  },
})

prefetchCurrentRoute(queryClient, window.location.pathname)

ReactDOM.createRoot(document.getElementById('root')!).render(
  <React.StrictMode>
    <QueryClientProvider client={queryClient}>
      <App />
      <Toaster
        position="bottom-right"
        richColors
        duration={4000}
        toastOptions={{
          style: {
            fontFamily: "'Inter Variable', 'Inter Fallback', sans-serif",
          },
        }}
      />
    </QueryClientProvider>
  </React.StrictMode>
)