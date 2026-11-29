-- =====================================================
-- ARGOS - criação das tabelas (escopo SLA)
-- Rode ESTE arquivo primeiro e depois o script_inserts_prod.sql
-- ATENÇÃO: os DROP TABLE abaixo apagam as tabelas e os dados
-- existentes em argos_db para o script poder ser re-executado.
-- =====================================================

CREATE DATABASE IF NOT EXISTS argos_db
    CHARACTER SET utf8mb4
    COLLATE utf8mb4_unicode_ci;

USE argos_db;

DROP TABLE IF EXISTS alerta;
DROP TABLE IF EXISTS indisponibilidade;
DROP TABLE IF EXISTS violacao_sla;
DROP TABLE IF EXISTS componente;
DROP TABLE IF EXISTS dispositivo;
DROP TABLE IF EXISTS Contrato_SLA;
DROP TABLE IF EXISTS plano_sla;
DROP TABLE IF EXISTS tipo_componente;
DROP TABLE IF EXISTS modelo;
DROP TABLE IF EXISTS categoria;
DROP TABLE IF EXISTS usuario_empresa;
DROP TABLE IF EXISTS usuario;
DROP TABLE IF EXISTS empresa_fornecedora;
DROP TABLE IF EXISTS empresa_cliente;


-- -----------------------------------------------------
-- Empresas
-- -----------------------------------------------------
CREATE TABLE empresa_cliente (
    id_empresa INT PRIMARY KEY NOT NULL AUTO_INCREMENT,
    nome_fantasia VARCHAR(100) NOT NULL,
    cnpj VARCHAR(18) NOT NULL UNIQUE,
    criacao TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE empresa_fornecedora (
    id_empresa_fornecedora INT PRIMARY KEY NOT NULL AUTO_INCREMENT,
    nome_fantasia VARCHAR(100) NOT NULL,
    cnpj VARCHAR(18) NOT NULL UNIQUE,
    criado_em TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
);


-- -----------------------------------------------------
-- Usuários
-- -----------------------------------------------------
CREATE TABLE usuario (
    id_usuario INT PRIMARY KEY NOT NULL AUTO_INCREMENT,
    gestor_id INT,
    nome VARCHAR(250),
    email VARCHAR(250) NOT NULL UNIQUE,
    senha_hash VARCHAR(250),
    cargo VARCHAR(200) DEFAULT 'analista',
    ativo TINYINT(1) NOT NULL DEFAULT TRUE,
    token VARCHAR(100),
    criacao TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    fk_empresa_fornecedora INT NOT NULL,

    CONSTRAINT fk_usuario_gestor
        FOREIGN KEY (gestor_id)
        REFERENCES usuario(id_usuario),

    CONSTRAINT fk_usuario_empresa_fornecedora
        FOREIGN KEY (fk_empresa_fornecedora)
        REFERENCES empresa_fornecedora(id_empresa_fornecedora),

    INDEX fk_usuario_gestor_idx (gestor_id),
    INDEX fk_usuario_empresa_fornecedora_idx (fk_empresa_fornecedora)
);

CREATE TABLE usuario_empresa (
    usuario_id INT NOT NULL,
    empresa_id INT NOT NULL,
    criado_em TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,

    PRIMARY KEY (usuario_id, empresa_id),

    CONSTRAINT fk_usuario_empresa_usuario
        FOREIGN KEY (usuario_id)
        REFERENCES usuario(id_usuario),

    CONSTRAINT fk_usuario_empresa_empresa
        FOREIGN KEY (empresa_id)
        REFERENCES empresa_cliente(id_empresa),

    INDEX fk_usuario_empresa_empresa_idx (empresa_id)
);


-- -----------------------------------------------------
-- Catálogo de equipamentos e planos SLA
-- -----------------------------------------------------
CREATE TABLE categoria (
    id_categoria INT PRIMARY KEY NOT NULL AUTO_INCREMENT,
    nome VARCHAR(250) NOT NULL UNIQUE,
    criacao TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE modelo (
    id_modelo INT PRIMARY KEY NOT NULL AUTO_INCREMENT,
    categoria_id INT NOT NULL,
    nome_modelo VARCHAR(120) NOT NULL UNIQUE,
    sku VARCHAR(100) UNIQUE,
    data_ldos DATE NULL,
    criacao TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT fk_modelo_categoria
        FOREIGN KEY (categoria_id)
        REFERENCES categoria(id_categoria),

    INDEX fk_modelo_categoria_idx (categoria_id)
);

CREATE TABLE plano_sla (
    id_plano INT PRIMARY KEY NOT NULL AUTO_INCREMENT,
    codigo_plano VARCHAR(20) NOT NULL UNIQUE,
    nome_plano VARCHAR(100) NOT NULL,
    sigla_plano VARCHAR(30) NOT NULL,
    disponibilidade VARCHAR(120) NOT NULL,
    prazo_tac VARCHAR(45) NOT NULL,
    detalhe_tac VARCHAR(120) NOT NULL,
    prazo_rma VARCHAR(45) NOT NULL,
    horario_corte TIME NULL,
    cobre_fim_semana TINYINT(1) NOT NULL DEFAULT 0,
    janela_onsite VARCHAR(45) NOT NULL,
    detalhe_onsite VARCHAR(120) NOT NULL
);

CREATE TABLE Contrato_SLA (
    idContrato_SLA INT PRIMARY KEY NOT NULL AUTO_INCREMENT,
    fkEmpresa INT NOT NULL,
    -- Plano base (id 1) usado pelo cadastro de empresa, que não envia um plano
    fkPlano INT NOT NULL DEFAULT 1,
    nivel_sla VARCHAR(45) NOT NULL,
    limite_resposta VARCHAR(45) NOT NULL,
    status_sla VARCHAR(45) NOT NULL DEFAULT 'ativo',
    data_inicio DATE NULL,
    data_fim DATE NULL,

    CONSTRAINT fk_contrato_sla_empresa
        FOREIGN KEY (fkEmpresa)
        REFERENCES empresa_cliente(id_empresa),

    CONSTRAINT fk_contrato_sla_plano
        FOREIGN KEY (fkPlano)
        REFERENCES plano_sla(id_plano),

    INDEX fk_contrato_sla_empresa_idx (fkEmpresa),
    INDEX fk_contrato_sla_plano_idx (fkPlano)
);


-- -----------------------------------------------------
-- Dispositivos e componentes
-- -----------------------------------------------------
CREATE TABLE dispositivo (
    id_dispositivo INT PRIMARY KEY NOT NULL AUTO_INCREMENT,
    empresa_id INT NOT NULL,
    modelo_id INT NOT NULL,
    fk_contrato_sla INT NULL,
    nome_dispositivo VARCHAR(100) NOT NULL,
    ip VARCHAR(100) NOT NULL,
    endereco_mac VARCHAR(100) NOT NULL UNIQUE,
    numero_serie VARCHAR(100) NOT NULL,
    status_dispositivo VARCHAR(50) NOT NULL DEFAULT 'ativo',
    criacao TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT fk_dispositivo_empresa
        FOREIGN KEY (empresa_id)
        REFERENCES empresa_cliente(id_empresa),

    CONSTRAINT fk_dispositivo_modelo
        FOREIGN KEY (modelo_id)
        REFERENCES modelo(id_modelo),

    CONSTRAINT fk_dispositivo_contrato_sla
        FOREIGN KEY (fk_contrato_sla)
        REFERENCES Contrato_SLA(idContrato_SLA),

    INDEX fk_dispositivo_empresa_idx (empresa_id),
    INDEX fk_dispositivo_modelo_idx (modelo_id),
    INDEX fk_dispositivo_contrato_sla_idx (fk_contrato_sla)
);

CREATE TABLE tipo_componente (
    id_tipo INT PRIMARY KEY NOT NULL AUTO_INCREMENT,
    nome VARCHAR(100) NOT NULL,
    unidade_medida VARCHAR(50),
    criacao TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE componente (
    id_componente INT PRIMARY KEY NOT NULL AUTO_INCREMENT,
    dispositivo_id INT NOT NULL,
    tipo_id INT,
    nome_identificador VARCHAR(250) NOT NULL,
    capacidade DECIMAL(10,2),
    limiar_atencao DECIMAL(10,2),
    limiar_alto DECIMAL(10,2),
    limiar_critico DECIMAL(10,2),
    ativo TINYINT(1) NOT NULL DEFAULT TRUE,
    criacao TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT fk_componente_dispositivo
        FOREIGN KEY (dispositivo_id)
        REFERENCES dispositivo(id_dispositivo),

    CONSTRAINT fk_componente_tipo
        FOREIGN KEY (tipo_id)
        REFERENCES tipo_componente(id_tipo),

    INDEX fk_componente_dispositivo_idx (dispositivo_id),
    INDEX fk_componente_tipo_idx (tipo_id)
);


-- -----------------------------------------------------
-- Alertas e indisponibilidade
-- -----------------------------------------------------
CREATE TABLE alerta (
    idAlerta INT PRIMARY KEY NOT NULL AUTO_INCREMENT,
    registrado_em TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    nivel_alerta VARCHAR(45) NOT NULL,
    valor_registrado DECIMAL(10,2) NULL,
    unidade_medida VARCHAR(20) NULL,
    descricao VARCHAR(255) NULL,
    jira_key VARCHAR(30) NULL,
    status_jira VARCHAR(50) NULL,
    atualizado_em TIMESTAMP NULL DEFAULT NULL ON UPDATE CURRENT_TIMESTAMP,
    fkComponente INT NOT NULL,

    CONSTRAINT fk_alerta_componente
        FOREIGN KEY (fkComponente)
        REFERENCES componente(id_componente),

    UNIQUE KEY uq_alerta_evento (fkComponente, registrado_em, nivel_alerta),
    INDEX idx_alerta_jira_key (jira_key),
    INDEX fk_alerta_componente_idx (fkComponente)
);

CREATE TABLE indisponibilidade (
    idindisponibilidade INT PRIMARY KEY NOT NULL AUTO_INCREMENT,
    inicio_indisp TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    fim_indisp TIMESTAMP NULL DEFAULT NULL,
    fk_dispositivo INT NOT NULL,

    CONSTRAINT fk_indisponibilidade_dispositivo
        FOREIGN KEY (fk_dispositivo)
        REFERENCES dispositivo(id_dispositivo),

    INDEX fk_indisponibilidade_dispositivo_idx (fk_dispositivo)
);


-- -----------------------------------------------------
-- Chamados de SLA (histórico usado pelo /pedro)
-- -----------------------------------------------------
CREATE TABLE violacao_sla (
    id_violacao INT PRIMARY KEY NOT NULL AUTO_INCREMENT,
    dispositivo_id INT NOT NULL,
    tipo_sla VARCHAR(30) NOT NULL,
    prioridade VARCHAR(20) NOT NULL,
    status VARCHAR(30) NOT NULL DEFAULT 'aberto',
    chamado_jira VARCHAR(30),
    responsavel VARCHAR(250),
    descricao TEXT,
    ocorrido_em DATETIME NOT NULL,
    resolvido_em DATETIME NULL,
    criacao TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT fk_violacao_sla_dispositivo
        FOREIGN KEY (dispositivo_id)
        REFERENCES dispositivo(id_dispositivo),

    CONSTRAINT chk_violacao_sla_tipo
        CHECK (tipo_sla IN ('disponibilidade', 'resolucao', 'tempo_resposta')),
    CONSTRAINT chk_violacao_sla_prioridade
        CHECK (prioridade IN ('critico', 'alto', 'medio')),
    CONSTRAINT chk_violacao_sla_status
        CHECK (status IN ('aberto', 'em_atendimento', 'resolvido')),

    INDEX fk_violacao_sla_dispositivo_idx (dispositivo_id),
    INDEX violacao_sla_ocorrido_idx (ocorrido_em)
);
