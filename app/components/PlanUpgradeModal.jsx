'use client'

import { motion, AnimatePresence } from 'framer-motion'
import { X, Zap, Check, ArrowRight, Crown, Sparkles } from 'lucide-react'

const PLAN_DETAILS = {
  pro: {
    icon: Zap,
    color: 'amber',
    gradient: 'from-amber-500 to-yellow-500',
    glowColor: 'rgba(245,158,11,0.15)',
    borderColor: 'border-amber-500/30',
    features: [
      'Até 5 barbeiros cadastrados',
      'Serviços ilimitados',
      'Relatórios avançados',
      'Venda de produtos',
      'Notificações por WhatsApp',
    ],
  },
  studio: {
    icon: Crown,
    color: 'purple',
    gradient: 'from-violet-500 to-purple-600',
    glowColor: 'rgba(139,92,246,0.15)',
    borderColor: 'border-violet-500/30',
    features: [
      'Barbeiros ilimitados',
      'Clube de assinaturas para clientes',
      'Controle de estoque de produtos',
      'Dashboard multi-barbeiro completo',
      'Suporte VIP em 4h úteis',
    ],
  },
}

export default function PlanUpgradeModal({ isOpen, onClose, reason, targetPlan = 'pro', currentPlan }) {
  if (!isOpen) return null

  const details = PLAN_DETAILS[targetPlan] || PLAN_DETAILS.pro
  const Icon = details.icon
  const price = targetPlan === 'pro' ? 69 : 119
  const planLabel = targetPlan === 'pro' ? 'Pro' : 'Studio'

  return (
    <AnimatePresence>
      {isOpen && (
        <motion.div
          initial={{ opacity: 0 }}
          animate={{ opacity: 1 }}
          exit={{ opacity: 0 }}
          className="fixed inset-0 z-[100] flex items-center justify-center p-4"
          style={{ backgroundColor: 'rgba(0,0,0,0.7)', backdropFilter: 'blur(8px)' }}
          onClick={onClose}
        >
          <motion.div
            initial={{ opacity: 0, scale: 0.92, y: 24 }}
            animate={{ opacity: 1, scale: 1, y: 0 }}
            exit={{ opacity: 0, scale: 0.92, y: 24 }}
            transition={{ type: 'spring', damping: 20, stiffness: 300 }}
            onClick={e => e.stopPropagation()}
            className={`relative w-full max-w-md bg-[#0a0a0c] border ${details.borderColor} rounded-3xl overflow-hidden shadow-2xl`}
            style={{ boxShadow: `0 0 60px ${details.glowColor}` }}
          >
            {/* Glow de fundo */}
            <div
              className="absolute inset-0 opacity-5 pointer-events-none"
              style={{ background: `radial-gradient(circle at 50% 0%, ${details.glowColor}, transparent 70%)` }}
            />

            {/* Fechar */}
            <button
              onClick={onClose}
              className="absolute top-4 right-4 p-1.5 rounded-lg text-zinc-500 hover:text-zinc-300 hover:bg-zinc-800/50 transition-colors cursor-pointer z-10"
            >
              <X size={16} />
            </button>

            <div className="p-8 flex flex-col items-center text-center gap-6">
              {/* Badge do plano */}
              <div className="flex flex-col items-center gap-3">
                <div
                  className={`w-16 h-16 rounded-2xl flex items-center justify-center bg-gradient-to-br ${details.gradient} shadow-lg`}
                  style={{ boxShadow: `0 0 30px ${details.glowColor}` }}
                >
                  <Icon size={28} className="text-white" />
                </div>
                <div>
                  <p className="text-xs font-bold text-zinc-500 uppercase tracking-widest">Upgrade necessário</p>
                  <h2 className="text-2xl font-bold text-white mt-1">Plano {planLabel}</h2>
                </div>
              </div>

              {/* Motivo do bloqueio */}
              {reason && (
                <div className={`w-full px-4 py-3 rounded-xl border bg-${details.color === 'amber' ? 'amber' : 'violet'}-500/5 border-${details.color === 'amber' ? 'amber' : 'violet'}-500/15`}>
                  <p className="text-sm text-zinc-300 leading-relaxed">{reason}</p>
                </div>
              )}

              {/* Features do plano */}
              <div className="w-full flex flex-col gap-2 text-left">
                {details.features.map((f, i) => (
                  <div key={i} className="flex items-center gap-3">
                    <div className={`w-5 h-5 rounded-full flex items-center justify-center bg-gradient-to-br ${details.gradient} flex-shrink-0`}>
                      <Check size={10} className="text-white stroke-[3px]" />
                    </div>
                    <span className="text-sm text-zinc-300">{f}</span>
                  </div>
                ))}
              </div>

              {/* Preço */}
              <div className="w-full flex flex-col items-center gap-1">
                <div className="flex items-end gap-1">
                  <span className="text-4xl font-bold text-white">R$ {price}</span>
                  <span className="text-zinc-500 text-sm mb-1">/mês</span>
                </div>
                <p className="text-xs text-zinc-600">Cancele quando quiser. Sem fidelidade.</p>
              </div>

              {/* CTA */}
              <div className="w-full flex flex-col gap-2">
                <button
                  onClick={() => window.open('/checkout?plan=' + targetPlan, '_blank')}
                  className={`w-full py-3 rounded-xl font-bold text-sm flex items-center justify-center gap-2 transition-all cursor-pointer bg-gradient-to-r ${details.gradient} text-white shadow-lg hover:opacity-90 active:scale-[0.98]`}
                  style={{ boxShadow: `0 0 20px ${details.glowColor}` }}
                >
                  <Sparkles size={15} />
                  <span>Fazer Upgrade para {planLabel}</span>
                  <ArrowRight size={15} />
                </button>
                <button
                  onClick={onClose}
                  className="w-full py-2.5 rounded-xl text-sm text-zinc-500 hover:text-zinc-300 transition-colors cursor-pointer"
                >
                  Continuar no plano atual
                </button>
              </div>
            </div>
          </motion.div>
        </motion.div>
      )}
    </AnimatePresence>
  )
}
