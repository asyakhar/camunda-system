--
-- PostgreSQL database dump
--

SET statement_timeout = 0;
SET lock_timeout = 0;
SET idle_in_transaction_session_timeout = 0;
SET transaction_timeout = 0;
SET client_encoding = 'UTF8';
SET standard_conforming_strings = on;
SELECT pg_catalog.set_config('search_path', '', false);
SET check_function_bodies = false;
SET xmloption = content;
SET client_min_messages = warning;
SET row_security = off;

-- ====================================================================
-- 1. СОЗДАНИЕ ВСЕХ ПОЛЬЗОВАТЕЛЬСКИХ ТИПОВ (ENUM)
-- ====================================================================

CREATE TYPE public.order_status_enum AS ENUM (
    'черновик',
    'поиск_вагона',
    'ожидает_оплаты',
    'в_пути',
    'доставлен'
);
ALTER TYPE public.order_status_enum OWNER TO postgres;

CREATE TYPE public.service_name_enum AS ENUM (
    'страхование',
    'сопровождение',
    'терминальная_обработка'
);
ALTER TYPE public.service_name_enum OWNER TO postgres;

CREATE TYPE public.wagon_status_enum AS ENUM (
    'свободен',
    'забронирован',
    'в_пути',
    'на_ремонте'
);
ALTER TYPE public.wagon_status_enum OWNER TO postgres;

CREATE TYPE public.wagon_type_enum AS ENUM (
    'крытый',
    'полувагон',
    'платформа',
    'цистерна',
    'рефрижератор'
);
ALTER TYPE public.wagon_type_enum OWNER TO postgres;

CREATE TYPE public.user_type_enum AS ENUM (
    'INDIVIDUAL',
    'LEGAL_ENTITY'
);
ALTER TYPE public.user_type_enum OWNER TO postgres;

-- ====================================================================
-- 2. СОЗДАНИЕ ВСПОМОГАТЕЛЬНЫХ ФУНКЦИЙ И ТРИГГЕРОВ
-- ====================================================================

CREATE OR REPLACE FUNCTION public.update_updated_at_column()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = CURRENT_TIMESTAMP;
RETURN NEW;
END;
$$ LANGUAGE plpgsql;
ALTER FUNCTION public.update_updated_at_column() OWNER TO postgres;

CREATE OR REPLACE FUNCTION public.create_account_for_new_user()
RETURNS TRIGGER AS $$
DECLARE
new_account_number VARCHAR(20);
    counter INTEGER := 0;
    account_balance NUMERIC(15,2) := 50000000.00;
BEGIN
    IF NEW.user_type = 'INDIVIDUAL' THEN
        account_balance := 500000.00;
END IF;

    LOOP
IF NEW.user_type = 'INDIVIDUAL' THEN
            new_account_number := '40817810' ||
                                  substring(COALESCE(NEW.inn, '1234567890') from 1 for 8) ||
                                  lpad(floor(random() * 10000)::text, 4, '0');
ELSE
            new_account_number := '40702810' ||
                                  substring(COALESCE(NEW.inn, '1234567890') from 1 for 8) ||
                                  lpad(floor(random() * 10000)::text, 4, '0');
END IF;

        EXIT WHEN NOT EXISTS (SELECT 1 FROM public.company_accounts WHERE account_number = new_account_number);

        counter := counter + 1;
        IF counter > 10 THEN
            IF NEW.user_type = 'INDIVIDUAL' THEN
                new_account_number := '40817810' || lpad(floor(random() * 10000000000::bigint)::text, 12, '0');
ELSE
                new_account_number := '40702810' || lpad(floor(random() * 10000000000::bigint)::text, 12, '0');
END IF;
            EXIT;
END IF;
END LOOP;

INSERT INTO public.company_accounts (
    inn,
    company_name,
    account_number,
    balance,
    bik,
    bank_name,
    is_main,
    is_rzd_account,
    created_at,
    updated_at
) VALUES (
             NEW.inn,
             COALESCE(NEW.company_name, NEW.last_name || ' ' || NEW.first_name),
             new_account_number,
             account_balance,
             '044525225',
             'ПАО СБЕРБАНК',
             true,
             false,
             CURRENT_TIMESTAMP,
             CURRENT_TIMESTAMP
         );

RETURN NEW;
END;
$$ LANGUAGE plpgsql;
ALTER FUNCTION public.create_account_for_new_user() OWNER TO postgres;

SET default_tablespace = '';
SET default_table_access_method = heap;

-- ====================================================================
-- 3. СОЗДАНИЕ ТАБЛИЦ СТРУКТУРЫ БАЗЫ ДАННЫХ (ПЕРВИЧНЫЕ КЛЮЧИ ИНЛАЙН)
-- ====================================================================

CREATE TABLE public.users (
                              id uuid DEFAULT gen_random_uuid() NOT NULL PRIMARY KEY, -- Добавлен инлайн PK
                              email character varying(255) NOT NULL,
                              password_hash character varying(255) NOT NULL,
                              role character varying(255) DEFAULT 'USER' NOT NULL,
                              user_type character varying(50) DEFAULT 'LEGAL_ENTITY' NOT NULL,
                              company_name character varying(255),
                              inn character varying(20),
                              first_name character varying(255),
                              last_name character varying(255),
                              patronymic character varying(255),
                              phone character varying(20),
                              passport_series character varying(4),
                              passport_number character varying(6),
                              passport_issued_by character varying(255),
                              passport_issued_date date,
                              snils character varying(14),
                              registration_address text,
                              created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP
);
ALTER TABLE public.users OWNER TO postgres;

CREATE TABLE public.wagons (
                               id uuid DEFAULT gen_random_uuid() NOT NULL PRIMARY KEY, -- Добавлен инлайн PK
                               wagon_number character varying(50) NOT NULL,
                               wagon_type character varying(50) NOT NULL,
                               max_weight_kg integer NOT NULL,
                               max_volume_m3 integer NOT NULL,
                               current_station character varying(255) NOT NULL,
                               status character varying(50) DEFAULT 'свободен'::public.wagon_status_enum
);
ALTER TABLE public.wagons OWNER TO postgres;

CREATE TABLE public.orders (
                               id uuid DEFAULT gen_random_uuid() NOT NULL PRIMARY KEY, -- Добавлен инлайн PK
                               user_id uuid NOT NULL,
                               departure_station character varying(255) NOT NULL,
                               destination_station character varying(255) NOT NULL,
                               wagon_id uuid,
                               status character varying(255) DEFAULT 'черновик'::public.order_status_enum,
                               total_price numeric(10,2),
                               carbon_footprint_kg numeric(10,2),
                               created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP,
                               requested_wagon_type character varying(255) NOT NULL
);
ALTER TABLE public.orders OWNER TO postgres;

CREATE TABLE public.cargo (
                              id uuid DEFAULT gen_random_uuid() NOT NULL PRIMARY KEY, -- Добавлен инлайн PK
                              order_id uuid NOT NULL,
                              cargo_type character varying(255) NOT NULL,
                              weight_kg integer NOT NULL,
                              volume_m3 integer NOT NULL,
                              packaging_type character varying(100) NOT NULL
);
ALTER TABLE public.cargo OWNER TO postgres;

CREATE TABLE public.company_accounts (
                                         id uuid DEFAULT gen_random_uuid() NOT NULL PRIMARY KEY, -- Добавлен инлайн PK
                                         inn character varying(12),
                                         company_name character varying(255) NOT NULL,
                                         account_number character varying(20) NOT NULL,
                                         balance numeric(15,2) DEFAULT 0.00,
                                         bik character varying(9) NOT NULL,
                                         bank_name character varying(255) NOT NULL,
                                         created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP,
                                         updated_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP,
                                         is_main boolean DEFAULT false,
                                         is_rzd_account boolean DEFAULT false
);
ALTER TABLE public.company_accounts OWNER TO postgres;

CREATE TABLE public.order_services (
                                       id uuid DEFAULT gen_random_uuid() NOT NULL PRIMARY KEY, -- Добавлен инлайн PK
                                       order_id uuid NOT NULL,
                                       service_name public.service_name_enum NOT NULL,
                                       price numeric(10,2) NOT NULL
);
ALTER TABLE public.order_services OWNER TO postgres;

CREATE TABLE public.payments (
                                 id uuid DEFAULT gen_random_uuid() NOT NULL PRIMARY KEY, -- Добавлен инлайн PK
                                 order_id uuid NOT NULL,
                                 payment_id character varying(255),
                                 amount numeric(10,2) NOT NULL,
                                 status character varying(50) NOT NULL,
                                 payment_method character varying(100),
                                 company_name character varying(255),
                                 inn character varying(12),
                                 kpp character varying(9),
                                 bik character varying(9),
                                 account_number character varying(20),
                                 correspondent_account character varying(20),
                                 bank_name character varying(255),
                                 payment_purpose text,
                                 payment_document character varying(50),
                                 payment_date timestamp with time zone,
                                 created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP,
                                 paid_at timestamp with time zone,
                                 error_message text,
                                 metadata text
);
ALTER TABLE public.payments OWNER TO postgres;

CREATE TABLE public.station_distances (
                                          id uuid DEFAULT gen_random_uuid() NOT NULL PRIMARY KEY, -- Добавлен инлайн PK
                                          from_station character varying(255) NOT NULL,
                                          to_station character varying(255) NOT NULL,
                                          distance_km integer NOT NULL,
                                          updated_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP
);
ALTER TABLE public.station_distances OWNER TO postgres;

CREATE TABLE public.tariffs (
                                id uuid DEFAULT gen_random_uuid() NOT NULL PRIMARY KEY, -- Добавлен инлайн PK
                                cargo_type character varying(255) NOT NULL,
                                wagon_type character varying(255) NOT NULL,
                                base_rate numeric(10,2) NOT NULL,
                                coefficient numeric(5,2) DEFAULT 1.0,
                                description text,
                                created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP,
                                updated_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP
);
ALTER TABLE public.tariffs OWNER TO postgres;

CREATE TABLE public.wagon_schedule (
                                       id uuid DEFAULT gen_random_uuid() NOT NULL PRIMARY KEY, -- Добавлен инлайн PK
                                       wagon_id uuid NOT NULL,
                                       order_id uuid,
                                       departure_station character varying(255) NOT NULL,
                                       arrival_station character varying(255) NOT NULL,
                                       departure_date timestamp with time zone,
                                       arrival_date timestamp with time zone,
                                       status character varying(50) DEFAULT 'запланирован'::character varying,
                                       cargo_type character varying(255),
                                       cargo_weight_kg integer,
                                       created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP
);
ALTER TABLE public.wagon_schedule OWNER TO postgres;

CREATE TABLE public.wagon_tariffs (
                                      id uuid DEFAULT gen_random_uuid() NOT NULL PRIMARY KEY, -- Добавлен инлайн PK
                                      wagon_type character varying(50) NOT NULL,
                                      cargo_type character varying(255) NOT NULL,
                                      base_rate_per_km numeric(10,2) NOT NULL,
                                      coefficient numeric(5,2) DEFAULT 1.0,
                                      min_price numeric(10,2),
                                      description text
);
ALTER TABLE public.wagon_tariffs OWNER TO postgres;

CREATE TABLE public.individual_documents (
                                             id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
                                             user_id UUID NOT NULL REFERENCES public.users(id) ON DELETE CASCADE, -- Теперь это сработает идеально!
                                             document_type VARCHAR(50) NOT NULL,
                                             document_number VARCHAR(100) NOT NULL,
                                             file_url TEXT,
                                             verified BOOLEAN DEFAULT FALSE,
                                             verified_at TIMESTAMP WITH TIME ZONE,
                                             created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
                                             updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);
ALTER TABLE public.individual_documents OWNER TO postgres;

CREATE TRIGGER update_individual_documents_updated_at
    BEFORE UPDATE ON public.individual_documents
    FOR EACH ROW
    EXECUTE FUNCTION public.update_updated_at_column();

-- ====================================================================
-- 4. ОГРАНИЧЕНИЯ (CONSTRAINTS) И ИНДЕКСЫ
-- ====================================================================

ALTER TABLE ONLY public.cargo ADD CONSTRAINT cargo_order_id_key UNIQUE (order_id);
ALTER TABLE ONLY public.company_accounts ADD CONSTRAINT company_accounts_account_number_key UNIQUE (account_number);
ALTER TABLE ONLY public.company_accounts ADD CONSTRAINT company_accounts_inn_account_unique UNIQUE (inn, account_number);
ALTER TABLE ONLY public.payments ADD CONSTRAINT payments_payment_id_key UNIQUE (payment_id);
ALTER TABLE ONLY public.station_distances ADD CONSTRAINT station_distances_from_station_to_station_key UNIQUE (from_station, to_station);
ALTER TABLE ONLY public.tariffs ADD CONSTRAINT tariffs_cargo_type_wagon_type_key UNIQUE (cargo_type, wagon_type);
ALTER TABLE ONLY public.users ADD CONSTRAINT users_email_key UNIQUE (email);
ALTER TABLE ONLY public.wagon_tariffs ADD CONSTRAINT wagon_tariffs_wagon_type_cargo_type_key UNIQUE (wagon_type, cargo_type);
ALTER TABLE ONLY public.wagons ADD CONSTRAINT wagons_wagon_number_key UNIQUE (wagon_number);

CREATE INDEX idx_company_accounts_inn ON public.company_accounts USING btree (inn);
CREATE INDEX idx_company_accounts_main ON public.company_accounts USING btree (inn, is_main) WHERE (is_main = true);
CREATE INDEX idx_company_accounts_rzd ON public.company_accounts USING btree (is_rzd_account) WHERE (is_rzd_account = true);
CREATE INDEX idx_payments_created_at ON public.payments USING btree (created_at);
CREATE INDEX idx_payments_document ON public.payments USING btree (payment_document);
CREATE INDEX idx_payments_inn ON public.payments USING btree (inn);
CREATE INDEX idx_payments_inn_status ON public.payments USING btree (inn, status);
CREATE INDEX idx_payments_order_id ON public.payments USING btree (order_id);
CREATE INDEX idx_payments_payment_id ON public.payments USING btree (payment_id);
CREATE INDEX idx_payments_status ON public.payments USING btree (status);
CREATE INDEX idx_schedule_dates ON public.wagon_schedule USING btree (departure_date, arrival_date);
CREATE INDEX idx_schedule_status ON public.wagon_schedule USING btree (status);
CREATE INDEX idx_schedule_wagon ON public.wagon_schedule USING btree (wagon_id);
CREATE INDEX idx_station_distances_from_to ON public.station_distances USING btree (from_station, to_station);
CREATE INDEX idx_tariffs_cargo_type ON public.tariffs USING btree (cargo_type);
CREATE INDEX idx_tariffs_wagon_type ON public.tariffs USING btree (wagon_type);

CREATE TRIGGER after_user_insert
    AFTER INSERT ON public.users
    FOR EACH ROW
    EXECUTE FUNCTION public.create_account_for_new_user();

-- Внешние ключи (Выполняются в самом конце)
ALTER TABLE ONLY public.cargo ADD CONSTRAINT cargo_order_id_fkey FOREIGN KEY (order_id) REFERENCES public.orders(id) ON DELETE CASCADE;
ALTER TABLE ONLY public.payments ADD CONSTRAINT fk_payments_order FOREIGN KEY (order_id) REFERENCES public.orders(id) ON DELETE CASCADE;
ALTER TABLE ONLY public.order_services ADD CONSTRAINT order_services_order_id_fkey FOREIGN KEY (order_id) REFERENCES public.orders(id) ON DELETE CASCADE;
ALTER TABLE ONLY public.orders ADD CONSTRAINT orders_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.users(id) ON DELETE CASCADE;
ALTER TABLE ONLY public.orders ADD CONSTRAINT orders_wagon_id_fkey FOREIGN KEY (wagon_id) REFERENCES public.wagons(id) ON DELETE SET NULL;
ALTER TABLE ONLY public.wagon_schedule ADD CONSTRAINT wagon_schedule_order_id_fkey FOREIGN KEY (order_id) REFERENCES public.orders(id) ON DELETE SET NULL;
ALTER TABLE ONLY public.wagon_schedule ADD CONSTRAINT wagon_schedule_wagon_id_fkey FOREIGN KEY (wagon_id) REFERENCES public.wagons(id) ON DELETE CASCADE;

-- ====================================================================
-- 5. ЗАПОЛНЕНИЕ НАЧАЛЬНЫМИ (ТЕСТОВЫМИ) ДАННЫМИ
-- ====================================================================

INSERT INTO public.company_accounts (id, inn, company_name, account_number, balance, bik, bank_name, is_main, is_rzd_account) VALUES
    ('1eaaa54f-6bdd-42e4-86c1-48d62d0f0ed4', '7708503727', 'ОАО РЖД (Грузовые перевозки)', '40702810900000000001', 12200722.00, '044525225', 'ПАО СБЕРБАНК', true, true);

INSERT INTO public.users (id, email, password_hash, company_name, inn, role, user_type) VALUES
                                                                                            ('a0eebc99-9c0b-4ef8-bb6d-6bb9bd380a11', 'logistics@vector.ru', 'hashed_pwd_1', 'ООО Вектор', '7701234567', 'USER', 'LEGAL_ENTITY'),
                                                                                            ('b0eebc99-9c0b-4ef8-bb6d-6bb9bd380a22', 'supply@romashka.ru', 'hashed_pwd_2', 'ЗАО Ромашка', '7709876543', 'USER', 'LEGAL_ENTITY');

INSERT INTO public.wagons (id, wagon_number, wagon_type, max_weight_kg, max_volume_m3, current_station, status) VALUES
                                                                                                                    ('bad79eb0-3c4f-45cf-be5e-22ef2d710159', '99999999', 'крытый', 70000, 140, 'Москва-Товарная', 'свободен'),
                                                                                                                    ('22222222-2222-2222-2222-333333333333', '54353554', 'крытый', 71000, 120, 'Уфа', 'свободен'),
                                                                                                                    ('11111111-1111-1111-1111-454545454545', '45456445', 'крытый', 68000, 120, 'Москва', 'свободен');

INSERT INTO public.station_distances (id, from_station, to_station, distance_km) VALUES
                                                                                     ('a3fb16e1-5162-45a6-aaf3-e5a03c4de92b', 'Москва-Товарная', 'Санкт-Петербург-Товарный', 650),
                                                                                     ('93433509-1f1a-4b84-af82-e953e8665d67', 'Москва-Товарная', 'Екатеринбург-Товарный', 1667);

INSERT INTO public.wagon_tariffs (id, wagon_type, cargo_type, base_rate_per_km, coefficient, min_price) VALUES
                                                                                                            ('946b0a24-e152-4771-8db4-a3cf46835386', 'крытый', 'Электроника', 15.50, 1.20, 5000.00),
                                                                                                            ('bc54feb1-3779-4d02-a692-d70d899c333c', 'крытый', 'Оборудование', 18.00, 1.40, 6000.00);

-- PostgreSQL database dump complete