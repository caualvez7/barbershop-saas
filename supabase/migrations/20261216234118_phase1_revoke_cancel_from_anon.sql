-- O Supabase concede EXECUTE ao papel anon em toda função nova do schema
-- public (default privileges). O "revoke ... from public" da migration
-- anterior não remove essa concessão direta, então cancel_my_appointment
-- ficou chamável sem login. Não havia risco (sem login a função não acha
-- nenhum agendamento e falha), mas ela só faz sentido para cliente logado.
revoke execute on function public.cancel_my_appointment(uuid) from anon;
