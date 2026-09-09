'use client'

import { useEffect, useState, useRef, useCallback } from 'react'
import { supabaseBarber as supabase } from '../../../lib/supabase-barber'
import { useRouter } from 'next/navigation'
import DashboardLayout, { useTheme, useDashboard } from '../../components/DashboardLayout.jsx'
import { motion, AnimatePresence } from 'framer-motion'
import { 
  Calendar, DollarSign, Clock, CheckCircle2, User, 
  ChevronLeft, ChevronRight, X, Scissors, UserCheck
} from 'lucide-react'

export default function AppointmentsPage() {
  const router = useRouter()
  const { theme } = useTheme()
  const isDark = theme === 'dark'

  const { barbershop, loading: layoutLoading } = useDashboard()
  const [appointments, setAppointments] = useState([])
  const [loading, setLoading] = useState(true)

  // Modal
  const [selectedDate, setSelectedDate] = useState(null)
  const [modalOpen, setModalOpen] = useState(false)

  const isMountedRef = useRef(true)
  useEffect(() => {
    isMountedRef.current = true
    return () => { isMountedRef.current = false }
  }, [])

  // Mês atual (fixo)
  const now = new Date()
  const currentYear = now.getFullYear()
  const currentMonth = now.getMonth() // 0-indexed
  const todayDate = now.getDate()

  const monthName = new Date(currentYear, currentMonth, 1).toLocaleDateString('pt-BR', { month: 'long', year: 'numeric' })

  // Dias da semana em PT-BR
  const weekDays = ['Dom', 'Seg', 'Ter', 'Qua', 'Qui', 'Sex', 'Sáb']

  // Gerar grid do calendário
  const firstDayOfMonth = new Date(currentYear, currentMonth, 1).getDay()
  const daysInMonth = new Date(currentYear, currentMonth + 1, 0).getDate()

  // Array com as células do calendário (null = vazio, number = dia)
  const calendarCells = []
  for (let i = 0; i < firstDayOfMonth; i++) calendarCells.push(null)
  for (let d = 1; d <= daysInMonth; d++) calendarCells.push(d)
  // Preencher o final para completar a última semana
  while (calendarCells.length % 7 !== 0) calendarCells.push(null)

  // Formatar data como YYYY-MM-DD
  const formatDateKey = (day) => {
    const m = String(currentMonth + 1).padStart(2, '0')
    const d = String(day).padStart(2, '0')
    return `${currentYear}-${m}-${d}`
  }

  // Carregar agendamentos do mês inteiro
  const loadData = useCallback(async () => {
    if (!barbershop) return
    try {
      setLoading(true)
      const startDate = `${currentYear}-${String(currentMonth + 1).padStart(2, '0')}-01`
      const endDate = `${currentYear}-${String(currentMonth + 1).padStart(2, '0')}-${String(daysInMonth).padStart(2, '0')}`

      const { data, error } = await supabase
        .from('appointments')
        .select('id, customer_name, customer_whatsapp, date, time, status, barber_id, service_id, services(name, price), barbers(name)')
        .eq('barbershop_id', barbershop.id)
        .gte('date', startDate)
        .lte('date', endDate)
        .neq('status', 'Cancelado')
        .order('time', { ascending: true })

      if (!isMountedRef.current) return
      if (!error) setAppointments(data || [])
    } catch (err) {
      console.error('Erro ao carregar agendamentos:', err)
    } finally {
      if (isMountedRef.current) setLoading(false)
    }
  }, [barbershop, currentYear, currentMonth, daysInMonth])

  useEffect(() => {
    if (layoutLoading) return
    if (!barbershop) {
      if (isMountedRef.current) setLoading(false)
      const timer = setTimeout(() => {
        if (isMountedRef.current) router.push('/login')
      }, 3000)
      return () => clearTimeout(timer)
    }

    loadData()

    // Realtime
    const channel = supabase
      .channel(`appts-calendar-${barbershop.id}`)
      .on('postgres_changes', { event: '*', schema: 'public', table: 'appointments', filter: `barbershop_id=eq.${barbershop.id}` }, () => {
        loadData()
      })
      .subscribe()

    const onFocus = () => loadData()
    window.addEventListener('focus', onFocus)

    return () => {
      supabase.removeChannel(channel)
      window.removeEventListener('focus', onFocus)
    }
  }, [barbershop, layoutLoading, router, loadData])

  // Agrupar agendamentos por data
  const appointmentsByDate = {}
  appointments.forEach(appt => {
    if (!appointmentsByDate[appt.date]) appointmentsByDate[appt.date] = []
    appointmentsByDate[appt.date].push(appt)
  })

  // Estatísticas do mês
  const totalMes = appointments.length
  const confirmadosMes = appointments.filter(a => a.status === 'Confirmado' || a.status === 'Concluído').length
  const faturamentoMes = appointments
    .filter(a => a.status === 'Confirmado' || a.status === 'Concluído')
    .reduce((acc, a) => acc + Number(a.services?.price || 0), 0)

  // Agendamentos do dia selecionado (para o modal)
  const selectedDateKey = selectedDate ? formatDateKey(selectedDate) : null
  const selectedDayAppointments = selectedDateKey ? (appointmentsByDate[selectedDateKey] || []) : []

  const openDayModal = (day) => {
    setSelectedDate(day)
    setModalOpen(true)
  }

  const styles = {
    card: isDark 
      ? 'border-zinc-900 bg-[#0c0c0e]/50 backdrop-blur-xl shadow-xl' 
      : 'border-zinc-200/80 bg-white shadow-md',
    calendarDay: (day) => {
      const dateKey = formatDateKey(day)
      const hasAppts = appointmentsByDate[dateKey]?.length > 0
      const isToday = day === todayDate

      if (isToday && hasAppts) return isDark 
        ? 'bg-amber-500/15 border-amber-500/40 ring-1 ring-amber-500/20' 
        : 'bg-amber-50 border-amber-400 ring-1 ring-amber-300/30'
      if (isToday) return isDark 
        ? 'bg-zinc-800/60 border-amber-500/30 ring-1 ring-amber-500/15' 
        : 'bg-amber-50/50 border-amber-300'
      if (hasAppts) return isDark 
        ? 'bg-zinc-900/40 border-zinc-800 hover:border-amber-500/30 hover:bg-amber-500/5' 
        : 'bg-white border-zinc-200 hover:border-amber-400 hover:bg-amber-50/30 shadow-sm'
      return isDark 
        ? 'bg-zinc-950/20 border-zinc-900/40 hover:bg-zinc-900/20' 
        : 'bg-zinc-50/50 border-zinc-100 hover:bg-zinc-100/60'
    },
  }

  if (loading) {
    return (
      <DashboardLayout>
        <div className="flex flex-col gap-6 max-w-5xl mx-auto">
          <div className="h-10 w-64 bg-zinc-900/60 animate-pulse rounded-lg" />
          <div className="grid grid-cols-1 sm:grid-cols-3 gap-4">
            {[1, 2, 3].map(i => (
              <div key={i} className="h-28 bg-[#0c0c0e]/40 border border-zinc-900 rounded-2xl animate-pulse" />
            ))}
          </div>
          <div className="h-[500px] bg-[#0c0c0e]/40 border border-zinc-900 rounded-2xl animate-pulse" />
        </div>
      </DashboardLayout>
    )
  }

  return (
    <DashboardLayout>
      <div className="flex flex-col gap-6 max-w-5xl mx-auto pb-10">
        
        {/* TOPO */}
        <div>
          <h1 className={`text-2xl font-bold tracking-tight ${isDark ? 'text-white' : 'text-zinc-900'}`}>
            Agendamentos
          </h1>
          <p className="text-zinc-500 text-xs mt-0.5 capitalize">
            {monthName}
          </p>
        </div>

        {/* ESTATÍSTICAS DO MÊS */}
        <div className="grid grid-cols-1 sm:grid-cols-3 gap-4">
          {[
            { label: 'Agendamentos no mês', value: totalMes, icon: Calendar, color: 'text-amber-500' },
            { label: 'Confirmados / Concluídos', value: confirmadosMes, icon: CheckCircle2, color: 'text-emerald-500' },
            { label: 'Faturamento do mês', value: `R$ ${faturamentoMes.toFixed(2)}`, icon: DollarSign, color: 'text-yellow-500' },
          ].map((card, i) => {
            const Icon = card.icon
            return (
              <div key={i} className={`p-5 rounded-2xl border flex items-center justify-between transition-all duration-300 ${styles.card}`}>
                <div>
                  <p className="text-[10px] uppercase tracking-wider text-zinc-500 font-semibold">{card.label}</p>
                  <p className={`text-xl font-bold mt-1.5 ${isDark ? 'text-white' : 'text-zinc-900'}`}>{card.value}</p>
                </div>
                <div className={`p-2.5 rounded-xl ${isDark ? 'bg-zinc-950/60 border border-zinc-900' : 'bg-zinc-50 border border-zinc-100 shadow-sm'}`}>
                  <Icon size={18} className={card.color} />
                </div>
              </div>
            )
          })}
        </div>

        {/* CALENDÁRIO */}
        <div className={`p-6 rounded-2xl border ${styles.card}`}>
          
          {/* Header do Calendário */}
          <div className="flex items-center justify-between mb-6">
            <h2 className={`text-base font-bold flex items-center gap-2 ${isDark ? 'text-white' : 'text-zinc-900'}`}>
              <Calendar size={16} className="text-amber-500" />
              <span className="capitalize">{monthName}</span>
            </h2>
            <div className="flex items-center gap-1.5">
              <span className="flex items-center gap-1.5 text-[10px] text-zinc-500">
                <span className="w-2 h-2 rounded-full bg-amber-500/60" />
                Com agendamento
              </span>
            </div>
          </div>

          {/* Dias da Semana */}
          <div className="grid grid-cols-7 gap-1.5 mb-2">
            {weekDays.map(day => (
              <div key={day} className="text-center text-[10px] font-bold uppercase tracking-wider text-zinc-500 py-2">
                {day}
              </div>
            ))}
          </div>

          {/* Grid do Calendário */}
          <div className="grid grid-cols-7 gap-1.5">
            {calendarCells.map((day, idx) => {
              if (day === null) {
                return <div key={`empty-${idx}`} className="aspect-square rounded-xl" />
              }

              const dateKey = formatDateKey(day)
              const dayAppointments = appointmentsByDate[dateKey] || []
              const isToday = day === todayDate
              const hasAppts = dayAppointments.length > 0

              return (
                <button
                  key={day}
                  onClick={() => openDayModal(day)}
                  className={`aspect-square rounded-xl border flex flex-col items-start justify-start p-1.5 sm:p-2 transition-all duration-200 cursor-pointer overflow-hidden relative group ${styles.calendarDay(day)}`}
                >
                  {/* Número do dia */}
                  <span className={`text-xs sm:text-sm font-bold leading-none ${
                    isToday 
                      ? 'text-amber-500' 
                      : hasAppts 
                        ? (isDark ? 'text-zinc-200' : 'text-zinc-800')
                        : (isDark ? 'text-zinc-600' : 'text-zinc-400')
                  }`}>
                    {day}
                  </span>

                  {/* Indicadores de agendamento */}
                  {hasAppts && (
                    <div className="flex flex-col gap-0.5 mt-1 w-full overflow-hidden">
                      {dayAppointments.slice(0, 2).map((appt, i) => (
                        <div 
                          key={appt.id} 
                          className="hidden sm:flex items-center gap-1 w-full"
                        >
                          <span className="w-1 h-1 rounded-full bg-amber-500 flex-shrink-0" />
                          <span className={`text-[8px] leading-tight truncate ${isDark ? 'text-zinc-400' : 'text-zinc-600'}`}>
                            {appt.time?.slice(0, 5)} {appt.customer_name?.split(' ')[0]}
                          </span>
                        </div>
                      ))}
                      {dayAppointments.length > 2 && (
                        <span className="hidden sm:block text-[8px] text-amber-500/80 font-bold">
                          +{dayAppointments.length - 2} mais
                        </span>
                      )}
                      {/* Mobile: apenas dots */}
                      <div className="flex sm:hidden gap-0.5 mt-0.5">
                        {dayAppointments.slice(0, 3).map((_, i) => (
                          <span key={i} className="w-1 h-1 rounded-full bg-amber-500" />
                        ))}
                        {dayAppointments.length > 3 && (
                          <span className="w-1 h-1 rounded-full bg-amber-500/40" />
                        )}
                      </div>
                    </div>
                  )}

                  {/* Hover overlay */}
                  <div className="absolute inset-0 rounded-xl bg-amber-500/0 group-hover:bg-amber-500/[0.03] transition-colors" />
                </button>
              )
            })}
          </div>
        </div>

      </div>

      {/* MODAL DE DETALHES DO DIA */}
      <AnimatePresence>
        {modalOpen && (
          <motion.div
            initial={{ opacity: 0 }}
            animate={{ opacity: 1 }}
            exit={{ opacity: 0 }}
            className="fixed inset-0 z-[100] flex items-center justify-center p-4"
            style={{ backgroundColor: 'rgba(0,0,0,0.7)', backdropFilter: 'blur(8px)' }}
            onClick={() => setModalOpen(false)}
          >
            <motion.div
              initial={{ opacity: 0, scale: 0.92, y: 24 }}
              animate={{ opacity: 1, scale: 1, y: 0 }}
              exit={{ opacity: 0, scale: 0.92, y: 24 }}
              transition={{ type: 'spring', damping: 20, stiffness: 300 }}
              onClick={e => e.stopPropagation()}
              className={`relative w-full max-w-lg rounded-3xl overflow-hidden border ${
                isDark ? 'bg-[#0a0a0c] border-zinc-800' : 'bg-white border-zinc-200'
              } shadow-2xl max-h-[85vh] flex flex-col`}
            >
              {/* Header do Modal */}
              <div className={`px-6 py-5 flex items-center justify-between border-b ${isDark ? 'border-zinc-900' : 'border-zinc-100'}`}>
                <div className="flex items-center gap-3">
                  <div className="w-10 h-10 rounded-xl bg-gradient-to-br from-amber-500 to-yellow-500 flex items-center justify-center shadow-lg shadow-amber-500/20">
                    <Calendar size={18} className="text-white" />
                  </div>
                  <div>
                    <h3 className={`text-sm font-bold ${isDark ? 'text-white' : 'text-zinc-900'}`}>
                      {selectedDate && new Date(currentYear, currentMonth, selectedDate).toLocaleDateString('pt-BR', { 
                        weekday: 'long', day: 'numeric', month: 'long' 
                      })}
                    </h3>
                    <p className="text-[10px] text-zinc-500 uppercase tracking-wider font-bold mt-0.5">
                      {selectedDayAppointments.length} agendamento{selectedDayAppointments.length !== 1 ? 's' : ''}
                    </p>
                  </div>
                </div>
                <button
                  onClick={() => setModalOpen(false)}
                  className="p-1.5 rounded-lg text-zinc-500 hover:text-zinc-300 hover:bg-zinc-800/50 transition-colors cursor-pointer"
                >
                  <X size={16} />
                </button>
              </div>

              {/* Body do Modal */}
              <div className="flex-1 overflow-y-auto p-6">
                {selectedDayAppointments.length === 0 ? (
                  <div className="flex flex-col items-center justify-center py-12 gap-3">
                    <Calendar size={36} className="text-zinc-700" />
                    <p className={`text-sm font-medium ${isDark ? 'text-zinc-400' : 'text-zinc-500'}`}>
                      Sem agendamentos para esta data
                    </p>
                    <p className="text-xs text-zinc-600 text-center max-w-xs">
                      Nenhum cliente agendou para este dia. Os novos agendamentos aparecerão aqui automaticamente.
                    </p>
                  </div>
                ) : (
                  <div className="flex flex-col gap-3">
                    {selectedDayAppointments.map((appt, idx) => (
                      <motion.div
                        key={appt.id}
                        initial={{ opacity: 0, y: 8 }}
                        animate={{ opacity: 1, y: 0 }}
                        transition={{ delay: idx * 0.05 }}
                        className={`p-4 rounded-2xl border transition-all ${
                          isDark 
                            ? 'bg-zinc-900/30 border-zinc-800/60 hover:border-zinc-700' 
                            : 'bg-zinc-50 border-zinc-200 hover:border-zinc-300 shadow-sm'
                        }`}
                      >
                        {/* Linha 1: Cliente + Horário */}
                        <div className="flex items-center justify-between gap-3 mb-3">
                          <div className="flex items-center gap-2.5 min-w-0">
                            <div className="w-8 h-8 rounded-full bg-gradient-to-tr from-amber-500/20 to-yellow-500/10 flex items-center justify-center font-bold text-amber-500 text-xs border border-amber-500/10 flex-shrink-0">
                              {appt.customer_name?.charAt(0)?.toUpperCase() || 'C'}
                            </div>
                            <div className="min-w-0">
                              <p className={`text-sm font-bold truncate ${isDark ? 'text-zinc-100' : 'text-zinc-800'}`}>
                                {appt.customer_name}
                              </p>
                            </div>
                          </div>
                          <div className="flex items-center gap-1.5 flex-shrink-0">
                            <Clock size={12} className="text-amber-500/70" />
                            <span className={`text-sm font-bold font-mono ${isDark ? 'text-white' : 'text-zinc-900'}`}>
                              {appt.time?.slice(0, 5)}
                            </span>
                          </div>
                        </div>

                        {/* Linha 2: Serviço + Barbeiro + Status */}
                        <div className="flex flex-wrap items-center gap-2">
                          {/* Serviço */}
                          <span className={`text-[10px] font-bold px-2.5 py-1 rounded-lg flex items-center gap-1 ${
                            isDark ? 'bg-zinc-800/60 text-zinc-300' : 'bg-zinc-100 text-zinc-600'
                          }`}>
                            <Scissors size={9} />
                            {appt.services?.name || 'Serviço'}
                          </span>

                          {/* Barbeiro */}
                          <span className={`text-[10px] font-bold px-2.5 py-1 rounded-lg flex items-center gap-1 ${
                            isDark ? 'bg-zinc-800/60 text-zinc-300' : 'bg-zinc-100 text-zinc-600'
                          }`}>
                            <UserCheck size={9} />
                            {appt.barbers?.name || 'Sem barbeiro'}
                          </span>

                          {/* Status */}
                          <span className={`text-[10px] font-semibold px-2.5 py-1 rounded-lg border ${
                            appt.status === 'Confirmado' || appt.status === 'Concluído'
                              ? 'bg-emerald-500/10 text-emerald-500 border-emerald-500/10'
                              : appt.status === 'Cancelado'
                              ? 'bg-red-500/10 text-red-500 border-red-500/10'
                              : 'bg-amber-500/10 text-amber-500 border-amber-500/10'
                          }`}>
                            {appt.status}
                          </span>

                          {/* Preço */}
                          <span className="ml-auto text-sm font-bold bg-gradient-to-r from-amber-500 to-yellow-500 bg-clip-text text-transparent">
                            R$ {Number(appt.services?.price || 0).toFixed(2)}
                          </span>
                        </div>
                      </motion.div>
                    ))}
                  </div>
                )}
              </div>
            </motion.div>
          </motion.div>
        )}
      </AnimatePresence>
    </DashboardLayout>
  )
}