-- =====================================================
-- ARGOS - Carga Inicial de PRODUÇÃO
-- Execute APÓS o script_tabelas.sql em banco limpo.
-- =====================================================

USE argos_db;

-- 1. Empresa fornecedora
INSERT INTO empresa_fornecedora (nome_fantasia, cnpj) VALUES
('Cisco Systems', '67.670.067/0001-10');

-- 2. Catálogo de equipamentos e planos SLA
-- ids categoria: 1 Switch | 2 Firewall | 3 Router
INSERT INTO categoria (nome) VALUES
('Switch'),
('Firewall'),
('Router');

-- ids modelo: 1 Nexus 9300 | 2 Catalyst 9300 | 3 Firepower 1010 | 4 ISR 4331
INSERT INTO modelo (categoria_id, nome_modelo, sku, data_ldos) VALUES
(1, 'Cisco Nexus 9300',     'N9K-C93180YC-EX', '2029-10-31'),
(1, 'Cisco Catalyst 9300',  'C9300-48P',       '2030-04-30'),
(2, 'Cisco Firepower 1010', 'FPR1010-NGFW-K9', '2028-11-30'),
(3, 'Cisco ISR 4331',       'ISR4331/K9',      '2028-09-30');

-- ids plano: 1 8x5xNBD | 2 24x7x4 | 3 24x7x2
INSERT INTO plano_sla (
    codigo_plano, nome_plano, sigla_plano, disponibilidade,
    prazo_tac, detalhe_tac, prazo_rma, horario_corte,
    cobre_fim_semana, janela_onsite, detalhe_onsite
) VALUES
('SNTC-8X5XNBD', 'Smart Net Total Care 8x5xNBD', '8x5xNBD', 'Horário comercial (seg-sex, 8h às 17h)', 'Até 4 horas',    'Atendimento TAC em horário comercial', 'Próximo dia útil (NBD)', '15:00:00', 0, '8x5xNBD', 'Técnico onsite no próximo dia útil'),
('SNTC-24X7X4',  'Smart Net Total Care 24x7x4',  '24x7x4',  '24 horas por dia, 7 dias por semana',    'Até 1 hora',     'Atendimento TAC prioritário 24x7',     'Até 4 horas',            NULL,       1, '24x7x4',  'Técnico onsite em até 4 horas'),
('SNTC-24X7X2',  'Smart Net Total Care 24x7x2',  '24x7x2',  '24 horas por dia, 7 dias por semana',    'Até 30 minutos', 'Atendimento TAC crítico 24x7',         'Até 2 horas',            NULL,       1, '24x7x2',  'Técnico onsite em até 2 horas');

-- ids: 1 CPU | 2 Rede | 3 RAM | 4 Disco
INSERT INTO tipo_componente (nome, unidade_medida) VALUES
('CPU',   '%'),
('Rede',  '%'),
('RAM',   '%'),
('Disco', '%');

-- 3. Empresas clientes (ids: 1 Principal | 2 Alfa Telecom | 3 Beta Logística)
INSERT INTO empresa_cliente (nome_fantasia, cnpj) VALUES
('Empresa Cliente Principal', '00.000.000/0001-91'),
('Alfa Telecom Ltda',         '12.345.678/0001-95'),
('Beta Logística S.A.',       '98.765.432/0001-10');

-- Vínculo de equipe (só vincula usuários que já existirem no momento da execução)
INSERT INTO usuario_empresa (usuario_id, empresa_id)
SELECT u.id_usuario, e.id_empresa
FROM usuario u
CROSS JOIN empresa_cliente e;

-- 4. Contratos SLA (ids: 1 Principal | 2 Alfa | 3 Beta)
-- nivel_sla/limite_resposta espelham sigla_plano/prazo_tac do plano contratado
INSERT INTO Contrato_SLA (fkEmpresa, fkPlano, nivel_sla, limite_resposta, status_sla, data_inicio, data_fim) VALUES
(1, 2, '24x7x4', 'Até 1 hora',    'ativo', CURDATE(), DATE_ADD(CURDATE(), INTERVAL 1 YEAR)),
(2, 2, '24x7x4', 'Até 1 hora',    'ativo', CURDATE(), DATE_ADD(CURDATE(), INTERVAL 1 YEAR)),
(3, 3, '24x7x2', 'Até 30 minutos', 'ativo', CURDATE(), DATE_ADD(CURDATE(), INTERVAL 1 YEAR));

-- 5. Dispositivos
-- ids: 1 e 7 Principal | 2 a 4 Alfa Telecom | 5 e 6 Beta Logística
INSERT INTO dispositivo (
    empresa_id, modelo_id, fk_contrato_sla, nome_dispositivo,
    ip, endereco_mac, numero_serie, status_dispositivo
) VALUES
(1, 2, 1, 'Switch Core Cisco 01',    '192.168.0.100', '30:56:0f:06:7a:88', 'SN-PROD-01',  'ativo'),

-- Alfa Telecom Ltda (empresa 2 / contrato 2)
(2, 1, 2, 'Alfa - Switch Nexus 01',  '10.10.0.11',    '00:05:16:65:CE:F1', 'SN-ALFA-01',  'ativo'),
(2, 2, 2, 'Alfa - Switch Core 01',   '10.10.0.12',    'E8:C8:29:59:58:7B', 'SN-ALFA-02',  'ativo'),
(2, 3, 2, 'Alfa - Firewall 01',      '10.10.0.13',    '98:83:89:C5:0D:8E', 'SN-ALFA-03',  'ativo'),

-- Beta Logística S.A. (empresa 3 / contrato 3)
(3, 4, 3, 'Beta - Roteador Borda 01','172.16.0.11',   '00:05:16:68:76:8F', 'SN-BETA-01',  'ativo'),
(3, 2, 3, 'Beta - Switch Core 01',   '172.16.0.12',   '00:41:0E:C3:47:7B', 'SN-BETA-02',  'ativo'),

-- Empresa Cliente Principal (empresa 1 / contrato 1)
(1, 2, 1, 'Switch Core Cisco 02',    '192.168.0.101', '94:97:4F:5D:86:61', 'SN-PROD-02',  'ativo');

-- 6. Componentes (limiares operacionais)
-- Dispositivo 1 (original)
INSERT INTO componente (
    dispositivo_id, tipo_id, nome_identificador,
    capacidade, limiar_atencao, limiar_alto, limiar_critico
) VALUES
(1, 1, 'CPU',         100.00, 70.00, 80.00, 85.00),
(1, 3, 'Memória RAM',  16.00, 75.00, 85.00, 90.00),
(1, 4, 'Disco',       256.00, 75.00, 85.00, 90.00),
(1, 2, 'Rede',       1000.00, 15.00, 22.00, 30.00);

-- Dispositivos 2 a 7 (mesmo padrão de componentes e limiares)
INSERT INTO componente (
    dispositivo_id, tipo_id, nome_identificador,
    capacidade, limiar_atencao, limiar_alto, limiar_critico
)
SELECT d.id_dispositivo, c.tipo_id, c.nome_identificador,
       c.capacidade, c.limiar_atencao, c.limiar_alto, c.limiar_critico
FROM dispositivo d
CROSS JOIN (
    SELECT 1 AS tipo_id, 'CPU'         AS nome_identificador,  100.00 AS capacidade, 70.00 AS limiar_atencao, 80.00 AS limiar_alto, 85.00 AS limiar_critico
    UNION ALL SELECT 3, 'Memória RAM',   16.00, 75.00, 85.00, 90.00
    UNION ALL SELECT 4, 'Disco',        256.00, 75.00, 85.00, 90.00
    UNION ALL SELECT 2, 'Rede',        1000.00, 15.00, 22.00, 30.00
) c
WHERE d.id_dispositivo BETWEEN 2 AND 7;
