import axiosInstance from './axiosInstance'

export interface Event {
  id: string
  title: string
  description: string
  event_type: 'CONCIERTO' | 'EXPOSICION' | 'TALLER' | 'FERIA' | 'ESPECTACULO' | 'OTRO'
  start_date: string
  end_date: string
  location: string
  latitude?: string                  // DecimalField: DRF lo serializa como texto
  longitude?: string
  image_url?: string
  /** Enlace http(s) para comprar entradas; vacío o null si el evento no lo tiene. */
  ticket_url?: string | null
  is_published: boolean
  is_registered?: boolean            // solo con sesión: si el usuario ya está inscrito
  organizer: {
    id: string                       // UUID
    email: string
    first_name: string
    last_name: string
  }
  created_at: string
  updated_at: string
}

export interface CreateEventPayload {
  title: string
  description: string
  event_type: string
  start_date: string
  end_date: string
  location: string
  latitude?: number
  longitude?: number
  image_url?: string
  ticket_url?: string
  flyer?: File
  is_published?: boolean
}

interface PaginatedEventsResponse {
  results?: Event[]
}

export type EventsResponse = Event[] | PaginatedEventsResponse | null | undefined

export function normalizeEventsResponse(data: EventsResponse): Event[] {
  if (Array.isArray(data)) {
    return data
  }

  if (Array.isArray(data?.results)) {
    return data.results
  }

  return []
}

export const eventsApi = {
  // Obtener todos los eventos publicados
  getPublishedEvents: (params?: {
    event_type?: string
    start_date?: string
    end_date?: string
  }) => {
    return axiosInstance.get<EventsResponse>('/api/v1/events/', {
      params: {
        is_published: true,
        ...params,
      },
    })
  },

  // Obtener todos los eventos (solo para admin/cultural manager)
  getAllEvents: (params?: {
    event_type?: string
    start_date?: string
    end_date?: string
  }) => {
    return axiosInstance.get<EventsResponse>('/api/v1/events/', {
      params,
    })
  },

  // Obtener un evento específico
  getEventById: (id: string) => {
    return axiosInstance.get<Event>(`/api/v1/events/${id}/`)
  },

  // Crear un evento (solo admin/cultural manager)
  createEvent: (payload: CreateEventPayload) => {
    return axiosInstance.post<Event>('/api/v1/events/', payload)
  },

  // Crear un evento como artista/músico (pendiente de aprobación)
  createArtistEvent: (payload: CreateEventPayload) => {
    // Si hay un archivo de flyer, usar multipart/form-data
    if (payload.flyer) {
      const formData = new FormData()
      formData.append('title', payload.title)
      formData.append('description', payload.description)
      formData.append('event_type', payload.event_type)
      formData.append('start_date', payload.start_date)
      formData.append('end_date', payload.end_date)
      formData.append('location', payload.location)
      formData.append('is_published', 'false')
      if (payload.ticket_url) formData.append('ticket_url', payload.ticket_url)
      formData.append('flyer', payload.flyer)
      return axiosInstance.post<Event>('/api/v1/events/', formData, {
        headers: { 'Content-Type': 'multipart/form-data' },
      })
    }
    // Sin archivo: enviar JSON con image_url
    return axiosInstance.post<Event>('/api/v1/events/', {
      title: payload.title,
      description: payload.description,
      event_type: payload.event_type,
      start_date: payload.start_date,
      end_date: payload.end_date,
      location: payload.location,
      is_published: false,
      ...(payload.ticket_url && { ticket_url: payload.ticket_url }),
      ...(payload.image_url && { image_url: payload.image_url }),
    })
  },

  // Actualizar un evento (solo el organizador/admin)
  updateEvent: (id: string, payload: Partial<CreateEventPayload>) => {
    // Con un archivo de flyer nuevo va en multipart, con solo los campos que cambiaron
    if (payload.flyer) {
      const formData = new FormData()
      for (const [key, value] of Object.entries(payload)) {
        if (value !== undefined) formData.append(key, value instanceof File ? value : String(value))
      }
      return axiosInstance.patch<Event>(`/api/v1/events/${id}/`, formData, {
        headers: { 'Content-Type': 'multipart/form-data' },
      })
    }
    return axiosInstance.patch<Event>(`/api/v1/events/${id}/`, payload)
  },

  // Eliminar un evento (solo el organizador/admin)
  deleteEvent: (id: string) => {
    return axiosInstance.delete(`/api/v1/events/${id}/`)
  },

  // Registrarse en un evento
  registerToEvent: (id: string) => {
    return axiosInstance.post(`/api/v1/events/${id}/register/`, {})
  },

  // Cancelar la inscripción a un evento
  unregisterFromEvent: (id: string) => {
    return axiosInstance.delete(`/api/v1/events/${id}/register/`)
  },

  // Próximos eventos publicados desde un día (AAAA-MM-DD), para la vista de lista
  getUpcomingEvents: (fromDate: string) => {
    return axiosInstance.get<EventsResponse>('/api/v1/events/', {
      params: { is_published: true, start_date__gte: fromDate, page_size: 100 },
    })
  },

  // Eventos publicados hasta un día (AAAA-MM-DD), del más reciente al más antiguo
  getPastEvents: (untilDate: string) => {
    return axiosInstance.get<EventsResponse>('/api/v1/events/', {
      params: { is_published: true, start_date__lte: untilDate, page_size: 100 },
    })
  },

  // Obtener eventos por mes (para el calendario)
  getEventsByDateRange: (startDate: string, endDate: string) => {
    return axiosInstance.get<EventsResponse>('/api/v1/events/', {
      params: {
        is_published: true,
        start_date__gte: startDate,
        start_date__lte: endDate,
      },
    })
  },
}
