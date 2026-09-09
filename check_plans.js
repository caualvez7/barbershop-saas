import { createClient } from '@supabase/supabase-js'

const SUPABASE_URL = 'https://fclbjsemjcsdlktgniza.supabase.co'
const SUPABASE_ANON_KEY = 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImZjbGJqc2VtamNzZGxrdGduaXphIiwicm9sZSI6ImFub24iLCJpYXQiOjE3NzU1MjQ4NzcsImV4cCI6MjA5MTEwMDg3N30.jCINHRMfKBrkCgq1U8liOCCh0kQpa9c6hRtHz6qnZeI'

const supabase = createClient(SUPABASE_URL, SUPABASE_ANON_KEY)

async function checkSchema() {
  // Check current plan values in barbershops
  const { data: shops } = await supabase.from('barbershops').select('id, name, plan')
  console.log('Barbershops com planos:', shops)

  // Check barbers count per shop
  const { data: barbers } = await supabase.from('barbers').select('barbershop_id, name')
  console.log('\nBarbeiros por shop:', barbers?.reduce((acc, b) => {
    acc[b.barbershop_id] = (acc[b.barbershop_id] || 0) + 1
    return acc
  }, {}))

  // Check services count per shop
  const { data: services } = await supabase.from('services').select('barbershop_id, name')
  console.log('\nServiços por shop:', services?.reduce((acc, s) => {
    acc[s.barbershop_id] = (acc[s.barbershop_id] || 0) + 1
    return acc
  }, {}))
}

checkSchema()
