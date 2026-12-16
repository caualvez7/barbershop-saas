/**
 * Planos do SaaS (o que a barbearia paga para usar a plataforma).
 *
 * Esta é a única tabela de planos do front-end: landing, cadastro, checkout,
 * painel e modais de upgrade leem daqui.
 *
 * Os limites (barbeiros, serviços, produtos, planos para clientes) também são
 * garantidos pelo banco, na tabela public.saas_plans
 * (supabase/migrations/*_phase2_plans_and_payments.sql). Aqui eles servem só
 * para a interface avisar antes; quem decide é o banco. Ao mudar um limite,
 * mude nos dois lugares (o teste supabase/tests/rls_test.sql cobre o banco).
 *
 * No banco, barbershops.plan só aceita 'starter' | 'pro' | 'studio', e só o
 * servidor pode alterá-lo (depois da confirmação de pagamento).
 */

const PLANS = {
  starter: {
    plan: 'starter',
    label: 'Starter',
    price: 39,
    maxBarbers: 2,
    maxServices: 5,
    hasProducts: false,
    hasReports: false,
    hasWhatsApp: false,
    hasClientPlans: false,
    hasStock: false,
    upgradeTo: 'pro',
    highlights: [
      'Até 2 barbeiros cadastrados',
      'Até 5 serviços cadastrados',
      'Página pública de agendamento 24h',
      'Dashboard de agendamentos diários',
      'Suporte por e-mail',
    ],
  },
  pro: {
    plan: 'pro',
    label: 'Pro',
    price: 69,
    maxBarbers: 5,
    maxServices: Infinity,
    hasProducts: true,
    hasReports: true,
    hasWhatsApp: true,
    hasClientPlans: false,
    hasStock: false,
    upgradeTo: 'studio',
    highlights: [
      'Até 5 barbeiros cadastrados',
      'Serviços ilimitados',
      'Lembretes via WhatsApp automáticos',
      'Venda de produtos no salão',
      'Relatórios financeiros avançados',
      'Suporte prioritário via WhatsApp',
    ],
  },
  studio: {
    plan: 'studio',
    label: 'Studio',
    price: 119,
    maxBarbers: Infinity,
    maxServices: Infinity,
    hasProducts: true,
    hasReports: true,
    hasWhatsApp: true,
    hasClientPlans: true,
    hasStock: true,
    upgradeTo: null,
    highlights: [
      'Barbeiros ilimitados',
      'Clube de assinaturas para clientes (VIP)',
      'Controle de estoque de produtos',
      'Dashboard multi-barbeiro completo',
      'Suporte VIP com atendimento em 4h',
    ],
  },
}

export const PLAN_IDS = Object.keys(PLANS)

export function isValidPlan(plan) {
  return Object.prototype.hasOwnProperty.call(PLANS, plan)
}

// Retorna limites e textos do plano. Valor desconhecido cai no Starter, que é
// o plano em que toda barbearia começa.
export function getPlanFeatures(plan) {
  const features = PLANS[isValidPlan(plan) ? plan : 'starter']
  const upgrade = features.upgradeTo ? PLANS[features.upgradeTo] : null
  return {
    ...features,
    upgradeLabel: upgrade?.label ?? null,
    upgradePrice: upgrade?.price ?? null,
  }
}

export function canAddBarber(plan, currentActiveCount) {
  return currentActiveCount < getPlanFeatures(plan).maxBarbers
}

export function canAddService(plan, currentCount) {
  return currentCount < getPlanFeatures(plan).maxServices
}
