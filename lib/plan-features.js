/**
 * Plan Features — BarberShop SaaS
 * Mapeamento de features e limites por plano.
 * Os valores de plano no banco: 'starter' | 'pro' | 'studio'
 * (legacy: 'basic' → starter, 'plus' → pro, 'premium' → studio)
 */

export const PLAN_NAMES = {
  starter: 'Starter',
  pro: 'Pro',
  studio: 'Studio',
  // legacy aliases
  basic: 'Starter',
  plus: 'Pro',
  premium: 'Studio',
}

export const PLAN_PRICES = {
  starter: 39,
  pro: 69,
  studio: 119,
  basic: 39,
  plus: 69,
  premium: 119,
}

// Normaliza o plano (legacy → novo nome)
export function normalizePlan(plan) {
  const map = { basic: 'starter', plus: 'pro', premium: 'studio' }
  return map[plan] || plan || 'starter'
}

// Retorna os limites e features do plano
export function getPlanFeatures(rawPlan) {
  const plan = normalizePlan(rawPlan)

  const features = {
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
      upgradeLabel: 'Pro',
      upgradePrice: 69,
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
      upgradeLabel: 'Studio',
      upgradePrice: 119,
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
      upgradeLabel: null,
      upgradePrice: null,
    },
  }

  return features[plan] || features.starter
}

// Verifica se pode adicionar mais um barbeiro
export function canAddBarber(rawPlan, currentCount) {
  const { maxBarbers } = getPlanFeatures(rawPlan)
  return currentCount < maxBarbers
}

// Verifica se pode adicionar mais um serviço
export function canAddService(rawPlan, currentCount) {
  const { maxServices } = getPlanFeatures(rawPlan)
  return currentCount < maxServices
}
