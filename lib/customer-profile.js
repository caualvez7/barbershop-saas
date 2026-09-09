/**
 * Recupere ou crie o perfil do cliente para a barbearia especificada.
 * Centraliza o tratamento de busca, herança de dados (nome/whatsapp) e concorrência de inserção.
 *
 * Evita duplicações usando busca com limit(1) (para não quebrar com PGRST116 quando houver múltiplos registros)
 * e reutiliza SEMPRE o perfil já existente.
 */
export async function getOrCreateCustomerProfile(supabase, user, shopData) {
  if (!user || !shopData) return null

  try {
    // 1. Buscar perfil do cliente na barbearia atual pelo user_id
    // Usamos limit(1) em vez de maybeSingle() para evitar erro caso já existam duplicatas
    const { data: existingList, error: listError } = await supabase
      .from('customers')
      .select('*')
      .eq('user_id', user.id)
      .eq('barbershop_id', shopData.id)
      .order('created_at', { ascending: false })
      .limit(1)

    if (!listError && existingList && existingList.length > 0) {
      return existingList[0]
    }

    // 2. Se não encontrou por user_id, tentar encontrar por email na mesma barbearia
    if (user.email) {
      const { data: emailList } = await supabase
        .from('customers')
        .select('*')
        .eq('email', user.email)
        .eq('barbershop_id', shopData.id)
        .order('created_at', { ascending: false })
        .limit(1)

      if (emailList && emailList.length > 0) {
        // Se encontrou por email mas não tinha user_id vinculado, vincular agora
        if (!emailList[0].user_id) {
          await supabase
            .from('customers')
            .update({ user_id: user.id })
            .eq('id', emailList[0].id)
        }
        return emailList[0]
      }
    }

    // 3. Se não encontrou, buscar dados em outra barbearia da plataforma para reusar nome/whatsapp
    const { data: otherProfiles } = await supabase
      .from('customers')
      .select('name, whatsapp')
      .eq('user_id', user.id)
      .limit(1)

    const name = otherProfiles?.[0]?.name || user.user_metadata?.name || user.email?.split('@')[0] || 'Cliente'
    const whatsapp = otherProfiles?.[0]?.whatsapp || user.user_metadata?.whatsapp || ''

    // 4. Inserir novo registro de cliente na barbearia
    const { data: inserted, error: insertError } = await supabase
      .from('customers')
      .insert({
        user_id: user.id,
        barbershop_id: shopData.id,
        name,
        email: user.email,
        whatsapp
      })
      .select()
      .single()

    if (!insertError && inserted) {
      return inserted
    }

    // 5. Se o insert falhou por corrida/conflito, buscar novamente
    const { data: fallbackList } = await supabase
      .from('customers')
      .select('*')
      .eq('user_id', user.id)
      .eq('barbershop_id', shopData.id)
      .order('created_at', { ascending: false })
      .limit(1)

    return fallbackList?.[0] || null
  } catch (err) {
    console.error('Erro em getOrCreateCustomerProfile:', err)
    return null
  }
}
