--
-- PostgreSQL database dump
--

\restrict 6zIQps0mPNbmPMO8KSRNqxdo8DXxdWKVpxXhRvfmP3OG55TzqsvdWeiq0tDPuRN

-- Dumped from database version 18.6
-- Dumped by pg_dump version 18.6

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

ALTER TABLE IF EXISTS ONLY public.users DROP CONSTRAINT IF EXISTS users_role_id_fkey;
ALTER TABLE IF EXISTS ONLY public.security_answers DROP CONSTRAINT IF EXISTS security_answers_user_id_fkey;
ALTER TABLE IF EXISTS ONLY public.riders DROP CONSTRAINT IF EXISTS riders_user_id_fkey;
ALTER TABLE IF EXISTS ONLY public.reviews DROP CONSTRAINT IF EXISTS reviews_user_id_fkey;
ALTER TABLE IF EXISTS ONLY public.reviews DROP CONSTRAINT IF EXISTS reviews_restaurant_id_fkey;
ALTER TABLE IF EXISTS ONLY public.reviews DROP CONSTRAINT IF EXISTS reviews_order_id_fkey;
ALTER TABLE IF EXISTS ONLY public.restaurants DROP CONSTRAINT IF EXISTS restaurants_owner_user_id_fkey;
ALTER TABLE IF EXISTS ONLY public.restaurants DROP CONSTRAINT IF EXISTS restaurants_category_id_fkey;
ALTER TABLE IF EXISTS ONLY public.payments DROP CONSTRAINT IF EXISTS payments_order_id_fkey;
ALTER TABLE IF EXISTS ONLY public.password_history DROP CONSTRAINT IF EXISTS password_history_user_id_fkey;
ALTER TABLE IF EXISTS ONLY public.otp_codes DROP CONSTRAINT IF EXISTS otp_codes_user_id_fkey;
ALTER TABLE IF EXISTS ONLY public.orders DROP CONSTRAINT IF EXISTS orders_user_id_fkey;
ALTER TABLE IF EXISTS ONLY public.orders DROP CONSTRAINT IF EXISTS orders_restaurant_id_fkey;
ALTER TABLE IF EXISTS ONLY public.orders DROP CONSTRAINT IF EXISTS orders_address_id_fkey;
ALTER TABLE IF EXISTS ONLY public.order_status_history DROP CONSTRAINT IF EXISTS order_status_history_order_id_fkey;
ALTER TABLE IF EXISTS ONLY public.order_items DROP CONSTRAINT IF EXISTS order_items_order_id_fkey;
ALTER TABLE IF EXISTS ONLY public.order_items DROP CONSTRAINT IF EXISTS order_items_menu_item_id_fkey;
ALTER TABLE IF EXISTS ONLY public.notifications DROP CONSTRAINT IF EXISTS notifications_user_id_fkey;
ALTER TABLE IF EXISTS ONLY public.notifications DROP CONSTRAINT IF EXISTS notifications_order_id_fkey;
ALTER TABLE IF EXISTS ONLY public.menu_items DROP CONSTRAINT IF EXISTS menu_items_restaurant_id_fkey;
ALTER TABLE IF EXISTS ONLY public.favorites DROP CONSTRAINT IF EXISTS favorites_user_id_fkey;
ALTER TABLE IF EXISTS ONLY public.favorites DROP CONSTRAINT IF EXISTS favorites_restaurant_id_fkey;
ALTER TABLE IF EXISTS ONLY public.delivery_modes DROP CONSTRAINT IF EXISTS delivery_modes_restaurant_id_fkey;
ALTER TABLE IF EXISTS ONLY public.deliveries DROP CONSTRAINT IF EXISTS deliveries_rider_id_fkey;
ALTER TABLE IF EXISTS ONLY public.deliveries DROP CONSTRAINT IF EXISTS deliveries_order_id_fkey;
ALTER TABLE IF EXISTS ONLY public.carts DROP CONSTRAINT IF EXISTS carts_user_id_fkey;
ALTER TABLE IF EXISTS ONLY public.carts DROP CONSTRAINT IF EXISTS carts_restaurant_id_fkey;
ALTER TABLE IF EXISTS ONLY public.cart_items DROP CONSTRAINT IF EXISTS cart_items_menu_item_id_fkey;
ALTER TABLE IF EXISTS ONLY public.cart_items DROP CONSTRAINT IF EXISTS cart_items_cart_id_fkey;
ALTER TABLE IF EXISTS ONLY public.audit_logs DROP CONSTRAINT IF EXISTS audit_logs_actor_user_id_fkey;
ALTER TABLE IF EXISTS ONLY public.addresses DROP CONSTRAINT IF EXISTS addresses_user_id_fkey;
ALTER TABLE IF EXISTS ONLY public.activity_log DROP CONSTRAINT IF EXISTS activity_log_user_id_fkey;
DROP INDEX IF EXISTS public.uq_orders_user_idempotency;
DROP INDEX IF EXISTS public.ix_users_username;
DROP INDEX IF EXISTS public.ix_users_role_id;
DROP INDEX IF EXISTS public.ix_users_phone_index;
DROP INDEX IF EXISTS public.ix_users_id_number;
DROP INDEX IF EXISTS public.ix_security_flags_target;
DROP INDEX IF EXISTS public.ix_security_flags_pattern;
DROP INDEX IF EXISTS public.ix_security_flags_flag_date;
DROP INDEX IF EXISTS public.ix_security_answers_user_id;
DROP INDEX IF EXISTS public.ix_reviews_user_id;
DROP INDEX IF EXISTS public.ix_reviews_restaurant_id;
DROP INDEX IF EXISTS public.ix_restaurants_category_id;
DROP INDEX IF EXISTS public.ix_password_history_user_id;
DROP INDEX IF EXISTS public.ix_password_history_created_at;
DROP INDEX IF EXISTS public.ix_otp_codes_user_id;
DROP INDEX IF EXISTS public.ix_otp_codes_target;
DROP INDEX IF EXISTS public.ix_otp_codes_purpose_target;
DROP INDEX IF EXISTS public.ix_otp_codes_purpose;
DROP INDEX IF EXISTS public.ix_otp_codes_expires_at;
DROP INDEX IF EXISTS public.ix_otp_codes_created_at;
DROP INDEX IF EXISTS public.ix_orders_user_id;
DROP INDEX IF EXISTS public.ix_orders_status;
DROP INDEX IF EXISTS public.ix_orders_restaurant_id;
DROP INDEX IF EXISTS public.ix_orders_placed_at;
DROP INDEX IF EXISTS public.ix_order_status_history_order_id;
DROP INDEX IF EXISTS public.ix_order_items_order_id;
DROP INDEX IF EXISTS public.ix_notifications_user_unread;
DROP INDEX IF EXISTS public.ix_notifications_user_id;
DROP INDEX IF EXISTS public.ix_notifications_created_at;
DROP INDEX IF EXISTS public.ix_menu_items_restaurant_id;
DROP INDEX IF EXISTS public.ix_login_attempts_username;
DROP INDEX IF EXISTS public.ix_ip_blocks_blocked_until;
DROP INDEX IF EXISTS public.ix_deliveries_rider_id;
DROP INDEX IF EXISTS public.ix_cart_items_cart_id;
DROP INDEX IF EXISTS public.ix_audit_logs_created_at;
DROP INDEX IF EXISTS public.ix_audit_logs_action;
DROP INDEX IF EXISTS public.ix_addresses_user_id;
DROP INDEX IF EXISTS public.ix_activity_log_username_typed;
DROP INDEX IF EXISTS public.ix_activity_log_user_id;
DROP INDEX IF EXISTS public.ix_activity_log_type_created;
DROP INDEX IF EXISTS public.ix_activity_log_ip_created;
DROP INDEX IF EXISTS public.ix_activity_log_ip_address;
DROP INDEX IF EXISTS public.ix_activity_log_event_type;
DROP INDEX IF EXISTS public.ix_activity_log_created_at;
ALTER TABLE IF EXISTS ONLY public.users DROP CONSTRAINT IF EXISTS users_pkey;
ALTER TABLE IF EXISTS ONLY public.users DROP CONSTRAINT IF EXISTS users_email_key;
ALTER TABLE IF EXISTS ONLY public.security_flags DROP CONSTRAINT IF EXISTS uq_flag_pattern_target_day;
ALTER TABLE IF EXISTS ONLY public.cart_items DROP CONSTRAINT IF EXISTS uq_cart_item;
ALTER TABLE IF EXISTS ONLY public.security_answers DROP CONSTRAINT IF EXISTS uq_answer_user_question;
ALTER TABLE IF EXISTS ONLY public.security_flags DROP CONSTRAINT IF EXISTS security_flags_pkey;
ALTER TABLE IF EXISTS ONLY public.security_answers DROP CONSTRAINT IF EXISTS security_answers_pkey;
ALTER TABLE IF EXISTS ONLY public.roles DROP CONSTRAINT IF EXISTS roles_pkey;
ALTER TABLE IF EXISTS ONLY public.roles DROP CONSTRAINT IF EXISTS roles_name_key;
ALTER TABLE IF EXISTS ONLY public.riders DROP CONSTRAINT IF EXISTS riders_user_id_key;
ALTER TABLE IF EXISTS ONLY public.riders DROP CONSTRAINT IF EXISTS riders_pkey;
ALTER TABLE IF EXISTS ONLY public.reviews DROP CONSTRAINT IF EXISTS reviews_pkey;
ALTER TABLE IF EXISTS ONLY public.reviews DROP CONSTRAINT IF EXISTS reviews_order_id_key;
ALTER TABLE IF EXISTS ONLY public.restaurants DROP CONSTRAINT IF EXISTS restaurants_pkey;
ALTER TABLE IF EXISTS ONLY public.promo_codes DROP CONSTRAINT IF EXISTS promo_codes_pkey;
ALTER TABLE IF EXISTS ONLY public.payments DROP CONSTRAINT IF EXISTS payments_pkey;
ALTER TABLE IF EXISTS ONLY public.payments DROP CONSTRAINT IF EXISTS payments_order_id_key;
ALTER TABLE IF EXISTS ONLY public.password_history DROP CONSTRAINT IF EXISTS password_history_pkey;
ALTER TABLE IF EXISTS ONLY public.otp_codes DROP CONSTRAINT IF EXISTS otp_codes_pkey;
ALTER TABLE IF EXISTS ONLY public.orders DROP CONSTRAINT IF EXISTS orders_pkey;
ALTER TABLE IF EXISTS ONLY public.order_status_history DROP CONSTRAINT IF EXISTS order_status_history_pkey;
ALTER TABLE IF EXISTS ONLY public.order_items DROP CONSTRAINT IF EXISTS order_items_pkey;
ALTER TABLE IF EXISTS ONLY public.notifications DROP CONSTRAINT IF EXISTS notifications_pkey;
ALTER TABLE IF EXISTS ONLY public.menu_items DROP CONSTRAINT IF EXISTS menu_items_pkey;
ALTER TABLE IF EXISTS ONLY public.login_attempts DROP CONSTRAINT IF EXISTS login_attempts_pkey;
ALTER TABLE IF EXISTS ONLY public.ip_blocks DROP CONSTRAINT IF EXISTS ip_blocks_pkey;
ALTER TABLE IF EXISTS ONLY public.ip_blocks DROP CONSTRAINT IF EXISTS ip_blocks_ip_address_key;
ALTER TABLE IF EXISTS ONLY public.favorites DROP CONSTRAINT IF EXISTS favorites_pkey;
ALTER TABLE IF EXISTS ONLY public.delivery_modes DROP CONSTRAINT IF EXISTS delivery_modes_pkey;
ALTER TABLE IF EXISTS ONLY public.deliveries DROP CONSTRAINT IF EXISTS deliveries_pkey;
ALTER TABLE IF EXISTS ONLY public.deliveries DROP CONSTRAINT IF EXISTS deliveries_order_id_key;
ALTER TABLE IF EXISTS ONLY public.categories DROP CONSTRAINT IF EXISTS categories_pkey;
ALTER TABLE IF EXISTS ONLY public.categories DROP CONSTRAINT IF EXISTS categories_name_key;
ALTER TABLE IF EXISTS ONLY public.carts DROP CONSTRAINT IF EXISTS carts_user_id_key;
ALTER TABLE IF EXISTS ONLY public.carts DROP CONSTRAINT IF EXISTS carts_pkey;
ALTER TABLE IF EXISTS ONLY public.cart_items DROP CONSTRAINT IF EXISTS cart_items_pkey;
ALTER TABLE IF EXISTS ONLY public.barangays DROP CONSTRAINT IF EXISTS barangays_pkey;
ALTER TABLE IF EXISTS ONLY public.barangays DROP CONSTRAINT IF EXISTS barangays_name_key;
ALTER TABLE IF EXISTS ONLY public.audit_logs DROP CONSTRAINT IF EXISTS audit_logs_pkey;
ALTER TABLE IF EXISTS ONLY public.app_settings DROP CONSTRAINT IF EXISTS app_settings_pkey;
ALTER TABLE IF EXISTS ONLY public.alembic_version DROP CONSTRAINT IF EXISTS alembic_version_pkc;
ALTER TABLE IF EXISTS ONLY public.addresses DROP CONSTRAINT IF EXISTS addresses_pkey;
ALTER TABLE IF EXISTS ONLY public.activity_log DROP CONSTRAINT IF EXISTS activity_log_pkey;
ALTER TABLE IF EXISTS public.users ALTER COLUMN id DROP DEFAULT;
ALTER TABLE IF EXISTS public.security_flags ALTER COLUMN id DROP DEFAULT;
ALTER TABLE IF EXISTS public.security_answers ALTER COLUMN id DROP DEFAULT;
ALTER TABLE IF EXISTS public.roles ALTER COLUMN id DROP DEFAULT;
ALTER TABLE IF EXISTS public.riders ALTER COLUMN id DROP DEFAULT;
ALTER TABLE IF EXISTS public.reviews ALTER COLUMN id DROP DEFAULT;
ALTER TABLE IF EXISTS public.restaurants ALTER COLUMN id DROP DEFAULT;
ALTER TABLE IF EXISTS public.payments ALTER COLUMN id DROP DEFAULT;
ALTER TABLE IF EXISTS public.password_history ALTER COLUMN id DROP DEFAULT;
ALTER TABLE IF EXISTS public.otp_codes ALTER COLUMN id DROP DEFAULT;
ALTER TABLE IF EXISTS public.orders ALTER COLUMN id DROP DEFAULT;
ALTER TABLE IF EXISTS public.order_status_history ALTER COLUMN id DROP DEFAULT;
ALTER TABLE IF EXISTS public.order_items ALTER COLUMN id DROP DEFAULT;
ALTER TABLE IF EXISTS public.notifications ALTER COLUMN id DROP DEFAULT;
ALTER TABLE IF EXISTS public.menu_items ALTER COLUMN id DROP DEFAULT;
ALTER TABLE IF EXISTS public.login_attempts ALTER COLUMN id DROP DEFAULT;
ALTER TABLE IF EXISTS public.ip_blocks ALTER COLUMN id DROP DEFAULT;
ALTER TABLE IF EXISTS public.deliveries ALTER COLUMN id DROP DEFAULT;
ALTER TABLE IF EXISTS public.categories ALTER COLUMN id DROP DEFAULT;
ALTER TABLE IF EXISTS public.carts ALTER COLUMN id DROP DEFAULT;
ALTER TABLE IF EXISTS public.cart_items ALTER COLUMN id DROP DEFAULT;
ALTER TABLE IF EXISTS public.barangays ALTER COLUMN id DROP DEFAULT;
ALTER TABLE IF EXISTS public.audit_logs ALTER COLUMN id DROP DEFAULT;
ALTER TABLE IF EXISTS public.addresses ALTER COLUMN id DROP DEFAULT;
ALTER TABLE IF EXISTS public.activity_log ALTER COLUMN id DROP DEFAULT;
DROP SEQUENCE IF EXISTS public.users_id_seq;
DROP TABLE IF EXISTS public.users;
DROP SEQUENCE IF EXISTS public.security_flags_id_seq;
DROP TABLE IF EXISTS public.security_flags;
DROP SEQUENCE IF EXISTS public.security_answers_id_seq;
DROP TABLE IF EXISTS public.security_answers;
DROP SEQUENCE IF EXISTS public.roles_id_seq;
DROP TABLE IF EXISTS public.roles;
DROP SEQUENCE IF EXISTS public.riders_id_seq;
DROP TABLE IF EXISTS public.riders;
DROP SEQUENCE IF EXISTS public.reviews_id_seq;
DROP TABLE IF EXISTS public.reviews;
DROP SEQUENCE IF EXISTS public.restaurants_id_seq;
DROP TABLE IF EXISTS public.restaurants;
DROP TABLE IF EXISTS public.promo_codes;
DROP SEQUENCE IF EXISTS public.payments_id_seq;
DROP TABLE IF EXISTS public.payments;
DROP SEQUENCE IF EXISTS public.password_history_id_seq;
DROP TABLE IF EXISTS public.password_history;
DROP SEQUENCE IF EXISTS public.otp_codes_id_seq;
DROP TABLE IF EXISTS public.otp_codes;
DROP SEQUENCE IF EXISTS public.orders_id_seq;
DROP TABLE IF EXISTS public.orders;
DROP SEQUENCE IF EXISTS public.order_status_history_id_seq;
DROP TABLE IF EXISTS public.order_status_history;
DROP SEQUENCE IF EXISTS public.order_items_id_seq;
DROP TABLE IF EXISTS public.order_items;
DROP SEQUENCE IF EXISTS public.notifications_id_seq;
DROP TABLE IF EXISTS public.notifications;
DROP SEQUENCE IF EXISTS public.menu_items_id_seq;
DROP TABLE IF EXISTS public.menu_items;
DROP SEQUENCE IF EXISTS public.login_attempts_id_seq;
DROP TABLE IF EXISTS public.login_attempts;
DROP SEQUENCE IF EXISTS public.ip_blocks_id_seq;
DROP TABLE IF EXISTS public.ip_blocks;
DROP TABLE IF EXISTS public.favorites;
DROP TABLE IF EXISTS public.delivery_modes;
DROP SEQUENCE IF EXISTS public.deliveries_id_seq;
DROP TABLE IF EXISTS public.deliveries;
DROP SEQUENCE IF EXISTS public.categories_id_seq;
DROP TABLE IF EXISTS public.categories;
DROP SEQUENCE IF EXISTS public.carts_id_seq;
DROP TABLE IF EXISTS public.carts;
DROP SEQUENCE IF EXISTS public.cart_items_id_seq;
DROP TABLE IF EXISTS public.cart_items;
DROP SEQUENCE IF EXISTS public.barangays_id_seq;
DROP TABLE IF EXISTS public.barangays;
DROP SEQUENCE IF EXISTS public.audit_logs_id_seq;
DROP TABLE IF EXISTS public.audit_logs;
DROP TABLE IF EXISTS public.app_settings;
DROP TABLE IF EXISTS public.alembic_version;
DROP SEQUENCE IF EXISTS public.addresses_id_seq;
DROP TABLE IF EXISTS public.addresses;
DROP SEQUENCE IF EXISTS public.activity_log_id_seq;
DROP TABLE IF EXISTS public.activity_log;
SET default_tablespace = '';

SET default_table_access_method = heap;

--
-- Name: activity_log; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.activity_log (
    id integer NOT NULL,
    event_type character varying(40) NOT NULL,
    username_typed character varying(120),
    user_id integer,
    ip_address character varying(45),
    user_agent character varying(255),
    details character varying(500),
    created_at timestamp without time zone NOT NULL
);


--
-- Name: activity_log_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.activity_log_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: activity_log_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.activity_log_id_seq OWNED BY public.activity_log.id;


--
-- Name: addresses; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.addresses (
    id integer NOT NULL,
    user_id integer NOT NULL,
    label character varying(60) NOT NULL,
    street character varying(255) NOT NULL,
    apt character varying(120),
    barangay character varying(120),
    city character varying(120) NOT NULL,
    is_default boolean NOT NULL,
    created_at timestamp without time zone NOT NULL,
    landmark character varying(100)
);


--
-- Name: addresses_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.addresses_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: addresses_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.addresses_id_seq OWNED BY public.addresses.id;


--
-- Name: alembic_version; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.alembic_version (
    version_num character varying(32) NOT NULL
);


--
-- Name: app_settings; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.app_settings (
    key character varying(60) NOT NULL,
    value character varying(255) NOT NULL
);


--
-- Name: audit_logs; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.audit_logs (
    id integer NOT NULL,
    actor_user_id integer,
    action character varying(60) NOT NULL,
    resource_type character varying(40),
    resource_id character varying(60),
    detail character varying(500),
    created_at timestamp without time zone NOT NULL
);


--
-- Name: audit_logs_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.audit_logs_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: audit_logs_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.audit_logs_id_seq OWNED BY public.audit_logs.id;


--
-- Name: barangays; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.barangays (
    id integer NOT NULL,
    name character varying(120) NOT NULL,
    delivery_fee numeric(6,2),
    is_deliverable boolean NOT NULL
);


--
-- Name: barangays_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.barangays_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: barangays_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.barangays_id_seq OWNED BY public.barangays.id;


--
-- Name: cart_items; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.cart_items (
    id integer NOT NULL,
    cart_id integer NOT NULL,
    menu_item_id integer NOT NULL,
    quantity smallint NOT NULL,
    CONSTRAINT ck_cart_qty CHECK (((quantity > 0) AND (quantity < 100)))
);


--
-- Name: cart_items_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.cart_items_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: cart_items_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.cart_items_id_seq OWNED BY public.cart_items.id;


--
-- Name: carts; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.carts (
    id integer NOT NULL,
    user_id integer NOT NULL,
    restaurant_id integer,
    promo_code character varying(40),
    updated_at timestamp without time zone
);


--
-- Name: carts_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.carts_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: carts_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.carts_id_seq OWNED BY public.carts.id;


--
-- Name: categories; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.categories (
    id integer NOT NULL,
    name character varying(40) NOT NULL,
    icon character varying(8),
    is_active boolean NOT NULL,
    sort_order integer NOT NULL
);


--
-- Name: categories_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.categories_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: categories_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.categories_id_seq OWNED BY public.categories.id;


--
-- Name: deliveries; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.deliveries (
    id integer NOT NULL,
    order_id integer NOT NULL,
    rider_id integer NOT NULL,
    status character varying(20) NOT NULL,
    picked_up_at timestamp without time zone,
    delivered_at timestamp without time zone,
    created_at timestamp without time zone NOT NULL,
    CONSTRAINT ck_delivery_status CHECK (((status)::text = ANY ((ARRAY['assigned'::character varying, 'picked_up'::character varying, 'delivered'::character varying])::text[])))
);


--
-- Name: deliveries_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.deliveries_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: deliveries_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.deliveries_id_seq OWNED BY public.deliveries.id;


--
-- Name: delivery_modes; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.delivery_modes (
    restaurant_id integer NOT NULL,
    mode character varying(20) NOT NULL
);


--
-- Name: favorites; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.favorites (
    user_id integer NOT NULL,
    restaurant_id integer NOT NULL,
    created_at timestamp without time zone NOT NULL
);


--
-- Name: ip_blocks; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.ip_blocks (
    id integer NOT NULL,
    ip_address character varying(45) NOT NULL,
    failures integer DEFAULT 0 NOT NULL,
    blocked_until timestamp without time zone NOT NULL,
    created_at timestamp without time zone NOT NULL
);


--
-- Name: ip_blocks_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.ip_blocks_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: ip_blocks_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.ip_blocks_id_seq OWNED BY public.ip_blocks.id;


--
-- Name: login_attempts; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.login_attempts (
    id integer NOT NULL,
    username character varying(120) NOT NULL,
    failures integer DEFAULT 0 NOT NULL,
    locked_until timestamp without time zone,
    last_ip character varying(45),
    updated_at timestamp without time zone NOT NULL
);


--
-- Name: login_attempts_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.login_attempts_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: login_attempts_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.login_attempts_id_seq OWNED BY public.login_attempts.id;


--
-- Name: menu_items; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.menu_items (
    id integer NOT NULL,
    restaurant_id integer NOT NULL,
    name character varying(120) NOT NULL,
    description character varying(200),
    price numeric(6,2) NOT NULL,
    calories integer,
    image_url text,
    tag character varying(60),
    is_bestseller boolean NOT NULL,
    is_available boolean NOT NULL,
    created_at timestamp without time zone NOT NULL
);


--
-- Name: menu_items_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.menu_items_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: menu_items_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.menu_items_id_seq OWNED BY public.menu_items.id;


--
-- Name: notifications; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.notifications (
    id integer NOT NULL,
    user_id integer NOT NULL,
    title character varying(120) NOT NULL,
    body character varying(500),
    order_id integer,
    is_read boolean DEFAULT false NOT NULL,
    created_at timestamp without time zone NOT NULL
);


--
-- Name: notifications_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.notifications_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: notifications_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.notifications_id_seq OWNED BY public.notifications.id;


--
-- Name: order_items; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.order_items (
    id integer NOT NULL,
    order_id integer NOT NULL,
    menu_item_id integer NOT NULL,
    quantity smallint NOT NULL,
    unit_price numeric(6,2) NOT NULL,
    name_snapshot character varying(120),
    CONSTRAINT ck_order_qty CHECK ((quantity > 0))
);


--
-- Name: order_items_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.order_items_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: order_items_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.order_items_id_seq OWNED BY public.order_items.id;


--
-- Name: order_status_history; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.order_status_history (
    id integer NOT NULL,
    order_id integer NOT NULL,
    status character varying(40) NOT NULL,
    note character varying(200),
    created_at timestamp without time zone NOT NULL
);


--
-- Name: order_status_history_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.order_status_history_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: order_status_history_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.order_status_history_id_seq OWNED BY public.order_status_history.id;


--
-- Name: orders; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.orders (
    id integer NOT NULL,
    user_id integer NOT NULL,
    restaurant_id integer NOT NULL,
    address_id integer,
    status character varying(30) NOT NULL,
    subtotal numeric(8,2) NOT NULL,
    delivery_fee numeric(6,2) NOT NULL,
    service_fee numeric(6,2) NOT NULL,
    discount numeric(8,2) NOT NULL,
    total numeric(8,2) NOT NULL,
    promo_code character varying(40),
    payment_method character varying(20) NOT NULL,
    customer_note character varying(300),
    placed_at timestamp without time zone NOT NULL,
    delivered_at timestamp without time zone,
    idempotency_key character varying(64),
    cancel_reason character varying(120),
    accept_by timestamp without time zone,
    customer_allergies character varying(100),
    customer_cuisine_preference character varying(30),
    customer_delivery_landmark character varying(100)
);


--
-- Name: orders_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.orders_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: orders_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.orders_id_seq OWNED BY public.orders.id;


--
-- Name: otp_codes; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.otp_codes (
    id integer NOT NULL,
    code_hash character varying(255) NOT NULL,
    purpose character varying(20) NOT NULL,
    target character varying(255) NOT NULL,
    user_id integer,
    expires_at timestamp without time zone NOT NULL,
    attempts integer DEFAULT 0 NOT NULL,
    used_at timestamp without time zone,
    created_at timestamp without time zone NOT NULL
);


--
-- Name: otp_codes_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.otp_codes_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: otp_codes_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.otp_codes_id_seq OWNED BY public.otp_codes.id;


--
-- Name: password_history; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.password_history (
    id integer NOT NULL,
    user_id integer NOT NULL,
    password_hash character varying(255) NOT NULL,
    created_at timestamp without time zone NOT NULL
);


--
-- Name: password_history_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.password_history_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: password_history_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.password_history_id_seq OWNED BY public.password_history.id;


--
-- Name: payments; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.payments (
    id integer NOT NULL,
    order_id integer NOT NULL,
    method character varying(20) NOT NULL,
    status character varying(20) NOT NULL,
    amount numeric(8,2) NOT NULL,
    reference_no character varying(60),
    created_at timestamp without time zone NOT NULL
);


--
-- Name: payments_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.payments_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: payments_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.payments_id_seq OWNED BY public.payments.id;


--
-- Name: promo_codes; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.promo_codes (
    code character varying(40) NOT NULL,
    discount_type character varying(10) NOT NULL,
    discount_value numeric(8,2) NOT NULL,
    min_order numeric(8,2) NOT NULL,
    is_active boolean NOT NULL,
    description character varying(200),
    times_used integer DEFAULT 0 NOT NULL,
    expires_at timestamp without time zone,
    max_uses integer,
    CONSTRAINT ck_promo_type CHECK (((discount_type)::text = ANY ((ARRAY['percent'::character varying, 'fixed'::character varying])::text[]))),
    CONSTRAINT ck_promo_value CHECK ((discount_value >= (0)::numeric))
);


--
-- Name: restaurants; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.restaurants (
    id integer NOT NULL,
    owner_user_id integer,
    name character varying(120) NOT NULL,
    category_id integer NOT NULL,
    cuisine character varying(120) NOT NULL,
    tags character varying(160),
    description text,
    image_url text,
    badge character varying(60),
    rating numeric(3,2) NOT NULL,
    rating_count integer NOT NULL,
    price_range character varying(20),
    delivery_fee numeric(6,2) NOT NULL,
    delivery_time_min smallint,
    delivery_time_max smallint,
    is_featured boolean NOT NULL,
    is_active boolean NOT NULL,
    is_open boolean NOT NULL,
    created_at timestamp without time zone NOT NULL,
    opening_hours text,
    busy_extra_minutes smallint
);


--
-- Name: restaurants_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.restaurants_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: restaurants_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.restaurants_id_seq OWNED BY public.restaurants.id;


--
-- Name: reviews; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.reviews (
    id integer NOT NULL,
    order_id integer NOT NULL,
    user_id integer NOT NULL,
    restaurant_id integer NOT NULL,
    rating smallint NOT NULL,
    comment character varying(500),
    created_at timestamp without time zone NOT NULL,
    CONSTRAINT ck_review_rating CHECK (((rating >= 1) AND (rating <= 5)))
);


--
-- Name: reviews_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.reviews_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: reviews_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.reviews_id_seq OWNED BY public.reviews.id;


--
-- Name: riders; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.riders (
    id integer NOT NULL,
    user_id integer NOT NULL,
    vehicle character varying(60),
    plate_number character varying(20),
    license_no character varying(40),
    is_available boolean NOT NULL,
    created_at timestamp without time zone NOT NULL,
    cash_remitted numeric(8,2) DEFAULT '0'::numeric NOT NULL
);


--
-- Name: riders_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.riders_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: riders_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.riders_id_seq OWNED BY public.riders.id;


--
-- Name: roles; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.roles (
    id integer NOT NULL,
    name character varying(20) NOT NULL
);


--
-- Name: roles_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.roles_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: roles_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.roles_id_seq OWNED BY public.roles.id;


--
-- Name: security_answers; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.security_answers (
    id integer NOT NULL,
    user_id integer NOT NULL,
    question_number integer NOT NULL,
    answer_hash character varying(255) NOT NULL,
    created_at timestamp without time zone NOT NULL
);


--
-- Name: security_answers_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.security_answers_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: security_answers_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.security_answers_id_seq OWNED BY public.security_answers.id;


--
-- Name: security_flags; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.security_flags (
    id integer NOT NULL,
    pattern character varying(40) NOT NULL,
    severity character varying(10) DEFAULT 'MED'::character varying NOT NULL,
    target character varying(120) NOT NULL,
    summary character varying(255),
    details character varying(500),
    flag_date timestamp without time zone NOT NULL,
    created_at timestamp without time zone NOT NULL
);


--
-- Name: security_flags_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.security_flags_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: security_flags_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.security_flags_id_seq OWNED BY public.security_flags.id;


--
-- Name: users; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.users (
    id integer NOT NULL,
    full_name character varying(120) NOT NULL,
    email character varying(255) NOT NULL,
    phone character varying(20),
    password_hash character varying(255) NOT NULL,
    role_id integer NOT NULL,
    is_active boolean NOT NULL,
    created_at timestamp without time zone NOT NULL,
    id_number character varying(20),
    username character varying(32),
    first_name character varying(24),
    middle_name character varying(24),
    last_name character varying(24),
    name_extension character varying(8),
    birthdate timestamp without time zone,
    age smallint,
    purok_street character varying(50),
    address_barangay character varying(50),
    address_city character varying(50),
    address_province character varying(50),
    address_country character varying(50),
    zip_code character varying(4),
    cuisine_preference character varying(30),
    allergies character varying(100),
    delivery_landmark character varying(100),
    privacy_consent_at timestamp without time zone,
    email_verified_at timestamp without time zone,
    phone_ciphertext text,
    phone_index character varying(64)
);


--
-- Name: users_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.users_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: users_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.users_id_seq OWNED BY public.users.id;


--
-- Name: activity_log id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.activity_log ALTER COLUMN id SET DEFAULT nextval('public.activity_log_id_seq'::regclass);


--
-- Name: addresses id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.addresses ALTER COLUMN id SET DEFAULT nextval('public.addresses_id_seq'::regclass);


--
-- Name: audit_logs id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.audit_logs ALTER COLUMN id SET DEFAULT nextval('public.audit_logs_id_seq'::regclass);


--
-- Name: barangays id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.barangays ALTER COLUMN id SET DEFAULT nextval('public.barangays_id_seq'::regclass);


--
-- Name: cart_items id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.cart_items ALTER COLUMN id SET DEFAULT nextval('public.cart_items_id_seq'::regclass);


--
-- Name: carts id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.carts ALTER COLUMN id SET DEFAULT nextval('public.carts_id_seq'::regclass);


--
-- Name: categories id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.categories ALTER COLUMN id SET DEFAULT nextval('public.categories_id_seq'::regclass);


--
-- Name: deliveries id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.deliveries ALTER COLUMN id SET DEFAULT nextval('public.deliveries_id_seq'::regclass);


--
-- Name: ip_blocks id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ip_blocks ALTER COLUMN id SET DEFAULT nextval('public.ip_blocks_id_seq'::regclass);


--
-- Name: login_attempts id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.login_attempts ALTER COLUMN id SET DEFAULT nextval('public.login_attempts_id_seq'::regclass);


--
-- Name: menu_items id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.menu_items ALTER COLUMN id SET DEFAULT nextval('public.menu_items_id_seq'::regclass);


--
-- Name: notifications id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.notifications ALTER COLUMN id SET DEFAULT nextval('public.notifications_id_seq'::regclass);


--
-- Name: order_items id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.order_items ALTER COLUMN id SET DEFAULT nextval('public.order_items_id_seq'::regclass);


--
-- Name: order_status_history id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.order_status_history ALTER COLUMN id SET DEFAULT nextval('public.order_status_history_id_seq'::regclass);


--
-- Name: orders id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.orders ALTER COLUMN id SET DEFAULT nextval('public.orders_id_seq'::regclass);


--
-- Name: otp_codes id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.otp_codes ALTER COLUMN id SET DEFAULT nextval('public.otp_codes_id_seq'::regclass);


--
-- Name: password_history id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.password_history ALTER COLUMN id SET DEFAULT nextval('public.password_history_id_seq'::regclass);


--
-- Name: payments id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.payments ALTER COLUMN id SET DEFAULT nextval('public.payments_id_seq'::regclass);


--
-- Name: restaurants id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.restaurants ALTER COLUMN id SET DEFAULT nextval('public.restaurants_id_seq'::regclass);


--
-- Name: reviews id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.reviews ALTER COLUMN id SET DEFAULT nextval('public.reviews_id_seq'::regclass);


--
-- Name: riders id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.riders ALTER COLUMN id SET DEFAULT nextval('public.riders_id_seq'::regclass);


--
-- Name: roles id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.roles ALTER COLUMN id SET DEFAULT nextval('public.roles_id_seq'::regclass);


--
-- Name: security_answers id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.security_answers ALTER COLUMN id SET DEFAULT nextval('public.security_answers_id_seq'::regclass);


--
-- Name: security_flags id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.security_flags ALTER COLUMN id SET DEFAULT nextval('public.security_flags_id_seq'::regclass);


--
-- Name: users id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.users ALTER COLUMN id SET DEFAULT nextval('public.users_id_seq'::regclass);


--
-- Data for Name: activity_log; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.activity_log (id, event_type, username_typed, user_id, ip_address, user_agent, details, created_at) FROM stdin;
343	LOGIN_SUCCESS	admin@cabago.ph	4	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	role=admin otp_skipped	2026-11-26 02:02:49.305923
344	ADMIN_VIEWED_DASHBOARD	\N	\N	\N	\N	monitoring dashboard opened	2026-11-26 02:02:52.26796
345	ADMIN_VIEWED_DASHBOARD	\N	\N	\N	\N	monitoring dashboard opened	2026-11-26 02:02:59.359697
4	OTP_SENT	owner01	2	testclient	testclient	purpose=login expires_in=4min	2026-11-11 15:22:38.863577
5	LOGIN_SUCCESS	owner01	2	testclient	testclient	\N	2026-11-11 15:22:39.230957
6	OTP_SENT	rider01	3	testclient	testclient	purpose=login expires_in=4min	2026-11-11 15:22:39.941212
7	LOGIN_SUCCESS	rider01	3	testclient	testclient	\N	2026-11-11 15:22:40.275945
8	OTP_SENT	admin01	4	testclient	testclient	purpose=login expires_in=4min	2026-11-11 15:22:40.821818
9	LOGIN_SUCCESS	admin01	4	testclient	testclient	\N	2026-11-11 15:22:41.129139
346	ADMIN_VIEWED_DASHBOARD	\N	\N	\N	\N	monitoring dashboard opened	2026-11-26 02:03:09.371831
354	LOGIN_SUCCESS	admin@cabago.ph	4	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	role=admin otp_skipped	2026-11-26 04:07:24.414465
12	OTP_SENT	owner01	2	testclient	testclient	purpose=login expires_in=4min	2026-11-11 15:23:07.952003
13	LOGIN_SUCCESS	owner01	2	testclient	testclient	\N	2026-11-11 15:23:08.320558
14	OTP_SENT	rider01	3	testclient	testclient	purpose=login expires_in=4min	2026-11-11 15:23:09.042565
15	LOGIN_SUCCESS	rider01	3	testclient	testclient	\N	2026-11-11 15:23:09.329019
16	OTP_SENT	admin01	4	testclient	testclient	purpose=login expires_in=4min	2026-11-11 15:23:09.933729
17	LOGIN_SUCCESS	admin01	4	testclient	testclient	\N	2026-11-11 15:23:10.248133
20	OTP_SENT	owner01	2	testclient	testclient	purpose=login expires_in=4min	2026-11-11 15:23:58.438233
21	LOGIN_SUCCESS	owner01	2	testclient	testclient	\N	2026-11-11 15:23:58.724723
22	OTP_SENT	rider01	3	testclient	testclient	purpose=login expires_in=4min	2026-11-11 15:23:59.280855
23	LOGIN_SUCCESS	rider01	3	testclient	testclient	\N	2026-11-11 15:23:59.562198
24	OTP_SENT	admin01	4	testclient	testclient	purpose=login expires_in=4min	2026-11-11 15:24:00.127211
25	LOGIN_SUCCESS	admin01	4	testclient	testclient	\N	2026-11-11 15:24:00.40611
28	OTP_SENT	owner01	2	testclient	testclient	purpose=login expires_in=4min	2026-11-11 15:24:46.535948
29	LOGIN_SUCCESS	owner01	2	testclient	testclient	\N	2026-11-11 15:24:46.899766
30	OTP_SENT	rider01	3	testclient	testclient	purpose=login expires_in=4min	2026-11-11 15:24:47.617303
31	LOGIN_SUCCESS	rider01	3	testclient	testclient	\N	2026-11-11 15:24:47.996422
32	OTP_SENT	admin01	4	testclient	testclient	purpose=login expires_in=4min	2026-11-11 15:24:48.717268
33	LOGIN_SUCCESS	admin01	4	testclient	testclient	\N	2026-11-11 15:24:49.064423
36	OTP_SENT	owner01	2	testclient	testclient	purpose=login expires_in=4min	2026-11-11 15:25:08.960907
37	LOGIN_SUCCESS	owner01	2	testclient	testclient	\N	2026-11-11 15:25:09.328883
38	OTP_SENT	rider01	3	testclient	testclient	purpose=login expires_in=4min	2026-11-11 15:25:09.928917
39	LOGIN_SUCCESS	rider01	3	testclient	testclient	\N	2026-11-11 15:25:10.239035
40	OTP_SENT	admin01	4	testclient	testclient	purpose=login expires_in=4min	2026-11-11 15:25:10.900919
41	LOGIN_SUCCESS	admin01	4	testclient	testclient	\N	2026-11-11 15:25:11.210801
42	OTP_SENT	rider01	3	testclient	testclient	purpose=login expires_in=4min	2026-11-11 15:25:30.509077
43	LOGIN_SUCCESS	rider01	3	testclient	testclient	\N	2026-11-11 15:25:30.88476
363	LOGIN_FAILED	jamester01	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	failures=4	2026-11-26 08:35:19.868053
365	RESET_REQUESTED	jamester01	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	\N	2026-11-26 08:35:57.788631
46	OTP_SENT	owner01	2	testclient	testclient	purpose=login expires_in=4min	2026-11-11 15:26:36.913997
47	LOGIN_SUCCESS	owner01	2	testclient	testclient	\N	2026-11-11 15:26:37.270124
48	OTP_SENT	rider01	3	testclient	testclient	purpose=login expires_in=4min	2026-11-11 15:26:37.980335
49	LOGIN_SUCCESS	rider01	3	testclient	testclient	\N	2026-11-11 15:26:38.343359
50	OTP_SENT	admin01	4	testclient	testclient	purpose=login expires_in=4min	2026-11-11 15:26:39.057214
51	LOGIN_SUCCESS	admin01	4	testclient	testclient	\N	2026-11-11 15:26:39.416056
52	ADMIN_VIEWED_DASHBOARD	\N	\N	\N	\N	monitoring dashboard opened	2026-11-11 15:26:40.342181
55	OTP_SENT	owner01	2	testclient	testclient	purpose=login expires_in=4min	2026-11-11 15:27:47.327916
56	LOGIN_SUCCESS	owner01	2	testclient	testclient	\N	2026-11-11 15:27:47.694781
57	OTP_SENT	rider01	3	testclient	testclient	purpose=login expires_in=4min	2026-11-11 15:27:48.440433
58	LOGIN_SUCCESS	rider01	3	testclient	testclient	\N	2026-11-11 15:27:48.806419
59	OTP_SENT	admin01	4	testclient	testclient	purpose=login expires_in=4min	2026-11-11 15:27:49.53256
60	LOGIN_SUCCESS	admin01	4	testclient	testclient	\N	2026-11-11 15:27:49.815355
61	ADMIN_VIEWED_DASHBOARD	\N	\N	\N	\N	monitoring dashboard opened	2026-11-11 15:27:50.534579
64	OTP_SENT	admin01	4	127.0.0.1	Python-urllib/3.14	purpose=login expires_in=4min	2026-11-11 16:31:15.112406
65	LOGIN_SUCCESS	admin01	4	127.0.0.1	Python-urllib/3.14	\N	2026-11-11 16:31:15.362619
66	ADMIN_VIEWED_DASHBOARD	\N	\N	\N	\N	monitoring dashboard opened	2026-11-11 16:31:15.376754
69	OTP_SENT	owner01	2	testclient	testclient	purpose=login expires_in=4min	2026-11-12 14:01:33.104318
70	LOGIN_SUCCESS	owner01	2	testclient	testclient	\N	2026-11-12 14:01:33.326301
71	OTP_SENT	rider01	3	testclient	testclient	purpose=login expires_in=4min	2026-11-12 14:01:33.778061
72	LOGIN_SUCCESS	rider01	3	testclient	testclient	\N	2026-11-12 14:01:34.004784
73	OTP_SENT	admin01	4	testclient	testclient	purpose=login expires_in=4min	2026-11-12 14:01:34.451262
74	LOGIN_SUCCESS	admin01	4	testclient	testclient	\N	2026-11-12 14:01:34.67956
75	ADMIN_VIEWED_DASHBOARD	\N	\N	\N	\N	monitoring dashboard opened	2026-11-12 14:01:35.32344
347	LOGIN_FAILED	ISRAELPI	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	failures=1	2026-11-26 02:06:02.14213
349	LOGIN_FAILED	ISRAELPI	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	failures=3	2026-11-26 02:06:11.046437
350	LOCKOUT_TIER_1	ISRAELPI	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	failures=3	2026-11-26 02:06:11.046442
366	OTP_SENT	jamester01	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	purpose=reset expires_in=4min	2026-11-26 08:35:57.788639
367	PASSWORD_CHANGED	jamester01	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	via reset	2026-11-26 08:37:09.833811
368	ALERT_EMAIL_SENT	jamester01	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	PASSWORD_CHANGED	2026-11-26 08:37:09.833817
373	ACCOUNT_VERIFIED	ftpi21	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/158.0.0.0 Safari/537.36	\N	2026-12-01 02:19:30.28635
355	REGISTERED	jamester01	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	id_number=1234-3121	2026-11-26 08:32:56.6145
356	OTP_SENT	jamester01	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	purpose=register expires_in=4min	2026-11-26 08:32:56.614507
357	ACCOUNT_VERIFIED	jamester01	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	\N	2026-11-26 08:33:26.50052
369	OTP_SENT	israelp	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	purpose=login expires_in=4min	2026-11-26 13:03:34.773679
374	LOGIN_FAILED	ftpi21	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/158.0.0.0 Safari/537.36	failures=1	2026-12-01 02:20:00.194088
173	REGISTERED	israelp	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	id_number=0010-1101	2026-11-25 03:18:30.85745
174	OTP_SENT	israelp	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	purpose=register expires_in=1min	2026-11-25 03:18:30.857456
175	ACCOUNT_VERIFIED	israelp	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	\N	2026-11-25 03:18:53.637612
178	OTP_SENT	israelp	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	purpose=login expires_in=1min	2026-11-25 06:08:38.172077
364	LOGIN_FAILED	jamester01	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	failures=5	2026-11-26 08:35:27.903008
370	LOGIN_SUCCESS	israelp	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	\N	2026-11-26 13:03:57.036893
375	LOGIN_FAILED	ftpi21	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/158.0.0.0 Safari/537.36	failures=2	2026-12-01 02:20:08.928525
102	LOGIN_FAILED	admin@cabago.ph	4	127.0.0.1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	failures=1	2026-11-14 04:52:27.695703
103	OTP_SENT	admin@cabago.ph	4	127.0.0.1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	purpose=login expires_in=1min	2026-11-14 04:52:57.794583
104	LOGIN_SUCCESS	admin@cabago.ph	4	127.0.0.1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	\N	2026-11-14 04:53:05.245019
105	ADMIN_VIEWED_DASHBOARD	\N	\N	\N	\N	monitoring dashboard opened	2026-11-15 13:55:53.190781
106	ADMIN_VIEWED_DASHBOARD	\N	\N	\N	\N	monitoring dashboard opened	2026-11-15 13:56:00.354986
107	OTP_SENT	admin@cabago.ph	4	127.0.0.1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	purpose=login expires_in=1min	2026-11-15 13:57:07.103257
108	LOGIN_SUCCESS	admin@cabago.ph	4	127.0.0.1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	\N	2026-11-15 13:57:09.627166
111	OTP_SENT	rider01	3	127.0.0.1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	purpose=login expires_in=1min	2026-11-15 15:05:48.088842
112	LOGIN_SUCCESS	rider01	3	127.0.0.1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	\N	2026-11-15 15:06:03.114393
113	OTP_SENT	owner01	2	127.0.0.1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	purpose=login expires_in=1min	2026-11-15 15:08:45.05694
114	LOGIN_SUCCESS	owner01	2	127.0.0.1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	\N	2026-11-15 15:09:00.907452
117	OTP_SENT	admin@cabago.ph	4	127.0.0.1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	purpose=login expires_in=1min	2026-11-19 01:28:03.028072
118	OTP_SENT	admin@cabago.ph	4	127.0.0.1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	purpose=login resent	2026-11-19 01:29:51.075574
119	OTP_FAILED	admin@cabago.ph	4	127.0.0.1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	purpose=login	2026-11-19 01:49:30.425669
120	OTP_SENT	admin@cabago.ph	4	127.0.0.1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	purpose=login resent	2026-11-19 01:49:37.73708
121	OTP_FAILED	admin@cabago.ph	\N	127.0.0.1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	purpose=login	2026-11-19 02:02:06.248845
122	LOGIN_FAILED	admin@cabago.ph	\N	127.0.0.1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	failures=1	2026-11-19 02:02:41.568589
123	LOGIN_FAILED	admin@cabago.ph	\N	127.0.0.1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	failures=2	2026-11-19 02:03:15.352786
124	OTP_SENT	admin01	4	127.0.0.1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	purpose=login expires_in=1min	2026-11-19 06:25:44.156245
125	LOGIN_SUCCESS	admin01	4	127.0.0.1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	\N	2026-11-19 06:26:15.603014
126	ADMIN_VIEWED_DASHBOARD	\N	\N	\N	\N	monitoring dashboard opened	2026-11-19 06:26:55.587766
127	ADMIN_VIEWED_DASHBOARD	\N	\N	\N	\N	monitoring dashboard opened	2026-11-19 06:26:55.772894
128	ADMIN_VIEWED_DASHBOARD	\N	\N	\N	\N	monitoring dashboard opened	2026-11-19 06:27:05.713568
129	ADMIN_VIEWED_DASHBOARD	\N	\N	\N	\N	monitoring dashboard opened	2026-11-19 06:27:15.7133
130	ADMIN_VIEWED_DASHBOARD	\N	\N	\N	\N	monitoring dashboard opened	2026-11-19 06:27:25.721424
131	ADMIN_VIEWED_DASHBOARD	\N	\N	\N	\N	monitoring dashboard opened	2026-11-19 06:27:35.721394
132	ADMIN_VIEWED_DASHBOARD	\N	\N	\N	\N	monitoring dashboard opened	2026-11-19 06:27:45.724015
133	ADMIN_VIEWED_DASHBOARD	\N	\N	\N	\N	monitoring dashboard opened	2026-11-19 06:27:55.72082
134	ADMIN_VIEWED_DASHBOARD	\N	\N	\N	\N	monitoring dashboard opened	2026-11-19 06:28:05.710848
135	ADMIN_VIEWED_DASHBOARD	\N	\N	\N	\N	monitoring dashboard opened	2026-11-19 06:28:15.717815
136	ADMIN_VIEWED_DASHBOARD	\N	\N	\N	\N	monitoring dashboard opened	2026-11-19 06:28:25.708604
137	ADMIN_VIEWED_DASHBOARD	\N	\N	\N	\N	monitoring dashboard opened	2026-11-19 06:28:35.709675
138	ADMIN_VIEWED_DASHBOARD	\N	\N	\N	\N	monitoring dashboard opened	2026-11-19 06:28:45.7142
139	ADMIN_VIEWED_DASHBOARD	\N	\N	\N	\N	monitoring dashboard opened	2026-11-19 06:28:55.722812
140	ADMIN_VIEWED_DASHBOARD	\N	\N	\N	\N	monitoring dashboard opened	2026-11-19 06:29:05.721855
141	ADMIN_VIEWED_DASHBOARD	\N	\N	\N	\N	monitoring dashboard opened	2026-11-19 06:29:15.719964
142	ADMIN_VIEWED_DASHBOARD	\N	\N	\N	\N	monitoring dashboard opened	2026-11-19 06:29:25.714737
143	ADMIN_VIEWED_DASHBOARD	\N	\N	\N	\N	monitoring dashboard opened	2026-11-19 06:29:35.7107
144	ADMIN_VIEWED_DASHBOARD	\N	\N	\N	\N	monitoring dashboard opened	2026-11-19 06:29:45.716697
380	ADMIN_VIEWED_DASHBOARD	\N	\N	\N	\N	monitoring dashboard opened	2026-12-01 04:00:41.382196
381	ADMIN_VIEWED_DASHBOARD	\N	\N	\N	\N	monitoring dashboard opened	2026-12-01 04:01:00.160531
382	ADMIN_VIEWED_DASHBOARD	\N	\N	\N	\N	monitoring dashboard opened	2026-12-01 04:01:00.79819
151	OTP_SENT	admin01	4	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/152.0.7977.167 Safari/537.36	purpose=login expires_in=1min	2026-11-24 23:52:32.027368
152	LOGIN_FAILED	admin@cabago.ph	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/152.0.7977.167 Safari/537.36	failures=20	2026-11-25 00:14:48.962043
153	LOCKOUT_TIER_3	admin@cabago.ph	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/152.0.7977.167 Safari/537.36	failures=20	2026-11-25 00:14:48.962054
154	OTP_SENT	admin01	4	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/152.0.7977.167 Safari/537.36	purpose=login expires_in=1min	2026-11-25 00:15:39.691289
155	LOGIN_FAILED	admin@cabago.ph	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	failures=21	2026-11-25 00:24:39.077041
156	LOCKOUT_TIER_3	admin@cabago.ph	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	failures=21	2026-11-25 00:24:39.077047
157	OTP_SENT	admin01	4	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/152.0.7977.167 Safari/537.36	purpose=login expires_in=1min	2026-11-25 01:51:47.789615
158	LOGIN_SUCCESS	admin01	4	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/152.0.7977.167 Safari/537.36	\N	2026-11-25 01:51:58.669822
159	LOGIN_FAILED	admin@cabago.ph	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	failures=22	2026-11-25 01:57:49.955125
160	LOCKOUT_TIER_3	admin@cabago.ph	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	failures=22	2026-11-25 01:57:49.955133
161	OTP_SENT	admin@cabago.ph	4	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	purpose=login expires_in=1min	2026-11-25 02:02:16.161777
162	LOGIN_SUCCESS	admin@cabago.ph	4	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	\N	2026-11-25 02:02:20.087185
163	ADMIN_VIEWED_DASHBOARD	\N	\N	\N	\N	monitoring dashboard opened	2026-11-25 02:02:39.393949
164	ADMIN_VIEWED_DASHBOARD	\N	\N	\N	\N	monitoring dashboard opened	2026-11-25 02:02:40.154729
165	OTP_SENT	admin@cabago.ph	4	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	purpose=login expires_in=1min	2026-11-25 02:24:36.471606
166	OTP_SENT	admin@cabago.ph	4	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	purpose=login expires_in=1min	2026-11-25 02:28:47.490389
167	OTP_SENT	admin@cabago.ph	4	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	purpose=login resent	2026-11-25 02:30:38.397637
168	LOGIN_SUCCESS	admin@cabago.ph	4	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	role=admin otp_skipped	2026-11-25 02:57:30.260937
169	OTP_SENT	owner01	2	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	purpose=login expires_in=1min	2026-11-25 03:00:10.228727
170	OTP_SENT	owner01	2	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	purpose=login resent	2026-11-25 03:03:09.677667
171	LOGIN_SUCCESS	rider01	3	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	role=rider otp_skipped	2026-11-25 03:04:08.217623
172	LOGIN_SUCCESS	rider01	3	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	role=rider otp_skipped	2026-11-25 03:13:16.150954
176	OTP_SENT	owner01	2	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	purpose=login expires_in=1min	2026-11-25 04:11:52.787273
177	LOGIN_SUCCESS	owner01	2	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	\N	2026-11-25 04:12:16.267776
180	OTP_SENT	owner01	2	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	purpose=login expires_in=1min	2026-11-25 06:13:21.526012
181	LOGIN_SUCCESS	owner01	2	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	\N	2026-11-25 06:13:40.886117
187	LOGIN_FAILED	OWNER01	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	failures=1	2026-11-25 06:23:29.746871
188	OTP_SENT	owner01	2	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	purpose=login expires_in=1min	2026-11-25 06:24:00.767446
189	LOGIN_SUCCESS	owner01	2	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	\N	2026-11-25 06:24:16.906415
190	LOGIN_FAILED	rider01	3	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	failures=1	2026-11-25 06:27:04.913506
191	LOGIN_FAILED	rider01	3	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	failures=2	2026-11-25 06:27:26.436883
192	LOGIN_SUCCESS	rider01	3	\N	\N	role=rider otp_skipped	2026-11-25 06:29:07.552067
193	LOGIN_FAILED	rider01	3	\N	\N	failures=1	2026-11-25 06:29:07.75612
194	LOGIN_FAILED	rider01	3	\N	\N	failures=2	2026-11-25 06:29:07.959764
195	LOGIN_FAILED	rider01	3	\N	\N	failures=3	2026-11-25 06:29:20.10033
196	LOCKOUT_TIER_1	rider01	3	\N	\N	failures=3	2026-11-25 06:29:20.100336
197	ALERT_EMAIL_SENT	rider01	3	\N	\N	LOCKOUT_TIER_1	2026-11-25 06:29:20.100338
198	LOGIN_SUCCESS	rider01	3	testclient	testclient	role=rider otp_skipped	2026-11-25 06:31:20.045494
199	LOGIN_SUCCESS	admin01	4	testclient	testclient	role=admin otp_skipped	2026-11-25 06:31:20.268849
200	OTP_SENT	owner01	2	testclient	testclient	purpose=login expires_in=1min	2026-11-25 06:31:20.687253
201	LOGIN_FAILED	Rider01	\N	testclient	testclient	failures=1	2026-11-25 06:31:24.370462
202	LOGIN_FAILED	rider01	3	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	failures=1	2026-11-25 06:33:19.815437
203	LOGIN_FAILED	rider01	3	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	failures=2	2026-11-25 06:35:56.23688
204	LOGIN_SUCCESS	rider01	3	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	role=rider otp_skipped	2026-11-25 06:42:52.003881
205	LOGIN_FAILED	owner01	2	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	failures=1	2026-11-25 06:43:46.718486
206	OTP_SENT	owner01	2	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	purpose=login expires_in=1min	2026-11-25 06:44:04.209706
207	OTP_FAILED	owner01	2	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	purpose=login	2026-11-25 06:44:16.096645
208	LOGIN_SUCCESS	owner01	2	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	\N	2026-11-25 06:44:32.885413
348	LOGIN_FAILED	ISRAELPI	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	failures=2	2026-11-26 02:06:06.831074
179	LOGIN_SUCCESS	israelp	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	\N	2026-11-25 06:09:00.89139
182	OTP_SENT	israelp	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	purpose=login expires_in=1min	2026-11-25 06:20:59.076427
183	OTP_FAILED	israelp	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	purpose=login	2026-11-25 06:21:12.452916
184	OTP_FAILED	\N	\N	\N	\N	purpose=login email send failed	2026-11-25 06:21:14.123296
185	OTP_SENT	israelp	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	purpose=login resent	2026-11-25 06:22:13.602922
186	LOGIN_SUCCESS	israelp	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	\N	2026-11-25 06:22:37.984636
358	LOGIN_FAILED	jamester01	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	failures=1	2026-11-26 08:34:40.274526
229	OTP_FAILED	\N	\N	\N	\N	purpose=reset email send failed	2026-11-25 08:11:35.042312
383	ADMIN_VIEWED_DASHBOARD	\N	\N	\N	\N	monitoring dashboard opened	2026-12-01 04:01:49.824109
384	ADMIN_VIEWED_DASHBOARD	\N	\N	\N	\N	monitoring dashboard opened	2026-12-01 04:01:50.721797
224	RESET_REQUESTED	ghost_account_zz	\N	testclient	testclient	unknown account	2026-11-25 07:22:35.943439
351	LOGIN_SUCCESS	rider01	3	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	role=rider otp_skipped	2026-11-26 02:07:37.884377
247	OTP_FAILED	\N	\N	\N	\N	purpose=login email send failed	2026-11-25 09:13:02.663864
386	ADMIN_VIEWED_DASHBOARD	\N	\N	\N	\N	monitoring dashboard opened	2026-12-01 05:58:18.009107
245	LOGIN_FAILED	ISRAELP	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	failures=1	2026-11-25 09:12:25.076964
250	LOGIN_SUCCESS	admin@cabago.ph	4	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	role=admin otp_skipped	2026-11-25 09:21:00.526421
251	ADMIN_VIEWED_DASHBOARD	\N	\N	\N	\N	monitoring dashboard opened	2026-11-25 09:21:24.77159
252	ADMIN_VIEWED_DASHBOARD	\N	\N	\N	\N	monitoring dashboard opened	2026-11-25 09:21:30.642307
253	ADMIN_VIEWED_DASHBOARD	\N	\N	\N	\N	monitoring dashboard opened	2026-11-25 09:21:58.8653
254	ADMIN_VIEWED_DASHBOARD	\N	\N	\N	\N	monitoring dashboard opened	2026-11-25 09:22:00.660873
255	ADMIN_VIEWED_DASHBOARD	\N	\N	\N	\N	monitoring dashboard opened	2026-11-25 09:22:10.665275
256	ADMIN_VIEWED_DASHBOARD	\N	\N	\N	\N	monitoring dashboard opened	2026-11-25 09:22:20.659832
257	ADMIN_VIEWED_DASHBOARD	\N	\N	\N	\N	monitoring dashboard opened	2026-11-25 09:22:45.440188
258	ADMIN_VIEWED_DASHBOARD	\N	\N	\N	\N	monitoring dashboard opened	2026-11-25 09:22:50.664392
259	ADMIN_VIEWED_DASHBOARD	\N	\N	\N	\N	monitoring dashboard opened	2026-11-25 09:23:02.431844
260	ADMIN_VIEWED_DASHBOARD	\N	\N	\N	\N	monitoring dashboard opened	2026-11-25 09:23:10.661407
263	LOGIN_SUCCESS	admin@cabago.ph	4	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	role=admin otp_skipped	2026-11-25 09:32:06.610259
264	ADMIN_VIEWED_DASHBOARD	\N	\N	\N	\N	monitoring dashboard opened	2026-11-25 09:32:08.496813
265	ADMIN_VIEWED_DASHBOARD	\N	\N	\N	\N	monitoring dashboard opened	2026-11-25 09:32:16.635281
278	LOGIN_SUCCESS	admin@cabago.ph	4	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	role=admin otp_skipped	2026-11-25 10:27:02.783971
279	OTP_SENT	owner01	2	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	purpose=login expires_in=4min	2026-11-25 10:29:44.797156
280	OTP_FAILED	\N	2	\N	\N	purpose=login email send failed	2026-11-25 10:29:47.827998
281	OTP_SENT	owner01	2	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	purpose=login expires_in=4min	2026-11-25 10:31:21.957842
282	LOGIN_SUCCESS	owner01	2	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	\N	2026-11-25 10:31:37.47045
283	LOGIN_FAILED	admin@cabago.h	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	failures=1	2026-11-25 14:54:22.858256
284	LOGIN_SUCCESS	admin@cabago.ph	4	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	role=admin otp_skipped	2026-11-25 14:54:55.055855
387	ADMIN_VIEWED_DASHBOARD	\N	\N	\N	\N	monitoring dashboard opened	2026-12-01 05:58:22.783098
290	OTP_SENT	owner01	2	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	purpose=login expires_in=4min	2026-11-25 15:07:43.91141
291	LOGIN_SUCCESS	owner01	2	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	\N	2026-11-25 15:08:01.513647
292	LOGIN_SUCCESS	admin@cabago.ph	4	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	role=admin otp_skipped	2026-11-25 15:12:21.261176
300	LOGIN_FAILED	admin@cabag.ph	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	failures=1	2026-11-25 23:38:57.274538
301	LOGIN_FAILED	admin@cabag.ph	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	failures=2	2026-11-25 23:39:16.684861
302	LOGIN_FAILED	admin@cabag.ph	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	failures=3	2026-11-25 23:39:42.797361
303	LOCKOUT_TIER_1	admin@cabag.ph	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	failures=3	2026-11-25 23:39:42.79737
315	LOGIN_FAILED	ISRAELP	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	failures=2	2026-11-26 00:00:40.874201
316	LOGIN_FAILED	ISRAELP	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	failures=3	2026-11-26 00:00:46.84256
317	LOCKOUT_TIER_1	ISRAELP	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	failures=3	2026-11-26 00:00:46.84257
227	RESET_REQUESTED	israelp	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	\N	2026-11-25 08:11:19.716135
228	OTP_SENT	israelp	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	purpose=reset expires_in=4min	2026-11-25 08:11:19.716143
230	RESET_REQUESTED	israelp	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	\N	2026-11-25 08:24:15.335725
231	OTP_SENT	israelp	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	purpose=reset expires_in=4min	2026-11-25 08:24:15.335731
236	OTP_FAILED	israelp	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	purpose=reset	2026-11-25 08:24:50.694524
359	LOGIN_FAILED	jamester01	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	failures=2	2026-11-26 08:34:45.804711
241	PASSWORD_CHANGED	israelp	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	via reset	2026-11-25 08:25:27.7072
242	ALERT_EMAIL_SENT	israelp	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	PASSWORD_CHANGED	2026-11-25 08:25:27.707208
243	OTP_SENT	israelp	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	purpose=login expires_in=4min	2026-11-25 08:25:44.283125
244	LOGIN_SUCCESS	israelp	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	\N	2026-11-25 08:26:03.748869
246	OTP_SENT	israelp	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	purpose=login expires_in=4min	2026-11-25 09:12:47.586108
248	OTP_SENT	israelp	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	purpose=login resent	2026-11-25 09:18:47.366825
249	LOGIN_SUCCESS	israelp	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	\N	2026-11-25 09:19:02.197858
261	RESET_REQUESTED	israelp	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	\N	2026-11-25 09:29:23.36063
262	OTP_SENT	israelp	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	purpose=reset expires_in=4min	2026-11-25 09:29:23.360635
266	RESET_REQUESTED	israelp	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	\N	2026-11-25 09:38:18.172406
267	OTP_SENT	israelp	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	purpose=reset expires_in=4min	2026-11-25 09:38:18.172409
268	OTP_SENT	israelp	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	purpose=login expires_in=4min	2026-11-25 09:39:13.42107
269	OTP_SENT	israelp	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	purpose=login expires_in=4min	2026-11-25 09:46:00.849741
270	LOGIN_SUCCESS	israelp	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	\N	2026-11-25 09:46:38.676428
271	OTP_SENT	israelp	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	purpose=login expires_in=4min	2026-11-25 10:04:32.285063
272	LOGIN_SUCCESS	israelp	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	\N	2026-11-25 10:04:45.95002
273	OTP_SENT	israelp	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	purpose=login expires_in=4min	2026-11-25 10:15:29.913275
274	LOGIN_SUCCESS	israelp	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	\N	2026-11-25 10:15:42.448712
275	REGISTERED	rayray	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	id_number=2411-0033	2026-11-25 10:18:31.998794
276	OTP_SENT	rayray	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	purpose=register expires_in=4min	2026-11-25 10:18:31.998799
277	ACCOUNT_VERIFIED	rayray	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	\N	2026-11-25 10:18:50.132152
285	OTP_SENT	israelp	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	purpose=login expires_in=4min	2026-11-25 14:56:53.971696
286	LOGIN_SUCCESS	israelp	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	\N	2026-11-25 14:57:13.757013
287	LOGIN_FAILED	israelp	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	failures=1	2026-11-25 15:00:27.21808
388	ADMIN_VIEWED_DASHBOARD	\N	\N	\N	\N	monitoring dashboard opened	2026-12-01 06:45:47.459093
389	ADMIN_VIEWED_DASHBOARD	\N	\N	\N	\N	monitoring dashboard opened	2026-12-01 06:45:48.89033
288	OTP_SENT	israelp	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	purpose=login expires_in=4min	2026-11-25 15:00:48.934424
289	LOGIN_SUCCESS	israelp	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	\N	2026-11-25 15:01:05.533184
293	LOGIN_FAILED	israelp	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	failures=1	2026-11-25 16:10:54.232949
294	LOGIN_FAILED	israelp	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	failures=2	2026-11-25 16:11:05.191701
295	LOGIN_FAILED	israelp	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	failures=3	2026-11-25 16:11:18.529043
296	LOCKOUT_TIER_1	israelp	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	failures=3	2026-11-25 16:11:18.529049
297	ALERT_EMAIL_SENT	israelp	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	LOCKOUT_TIER_1	2026-11-25 16:11:18.529051
298	OTP_SENT	israelp	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	purpose=login expires_in=4min	2026-11-25 23:37:33.384875
299	LOGIN_SUCCESS	israelp	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	\N	2026-11-25 23:38:05.348163
304	LOGIN_FAILED	israelp	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	failures=1	2026-11-25 23:45:31.246528
305	LOGIN_FAILED	israelp	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	failures=2	2026-11-25 23:45:42.509295
306	LOGIN_FAILED	israelp	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	failures=3	2026-11-25 23:45:53.951629
307	LOCKOUT_TIER_1	israelp	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	failures=3	2026-11-25 23:45:53.951636
308	ALERT_EMAIL_SENT	israelp	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	LOCKOUT_TIER_1	2026-11-25 23:45:53.951639
309	LOGIN_FAILED	israelp	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	failures=4	2026-11-25 23:50:05.744012
310	LOCKOUT_TIER_1	israelp	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	failures=4	2026-11-25 23:50:05.744019
311	ALERT_EMAIL_SENT	israelp	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	LOCKOUT_TIER_1	2026-11-25 23:50:05.744021
312	LOGIN_FAILED	israelp	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	failures=5	2026-11-25 23:53:00.8496
313	LOCKOUT_TIER_1	israelp	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	failures=5	2026-11-25 23:53:00.849607
314	ALERT_EMAIL_SENT	israelp	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	LOCKOUT_TIER_1	2026-11-25 23:53:00.849609
318	LOGIN_FAILED	israelp	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	failures=6	2026-11-26 01:47:35.800085
319	LOCKOUT_TIER_2	israelp	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	failures=6	2026-11-26 01:47:35.800097
320	ALERT_EMAIL_SENT	israelp	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	LOCKOUT_TIER_2	2026-11-26 01:47:35.800101
321	LOGIN_FAILED	israelp	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	failures=7	2026-11-26 01:48:25.099421
322	LOCKOUT_TIER_2	israelp	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	failures=7	2026-11-26 01:48:25.099429
323	ALERT_EMAIL_SENT	israelp	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	LOCKOUT_TIER_2	2026-11-26 01:48:25.099431
324	LOGIN_FAILED	israelp	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	failures=8	2026-11-26 01:50:05.163325
325	LOCKOUT_TIER_2	israelp	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	failures=8	2026-11-26 01:50:05.16333
326	ALERT_EMAIL_SENT	israelp	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	LOCKOUT_TIER_2	2026-11-26 01:50:05.163332
352	OTP_SENT	israelp	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	purpose=login expires_in=4min	2026-11-26 02:11:22.209578
353	LOGIN_SUCCESS	israelp	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	\N	2026-11-26 02:11:33.196758
360	LOGIN_FAILED	jamester01	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	failures=3	2026-11-26 08:34:54.766455
361	LOCKOUT_TIER_1	jamester01	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	failures=3	2026-11-26 08:34:54.766461
362	ALERT_EMAIL_SENT	jamester01	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/157.0.0.0 Safari/537.36	LOCKOUT_TIER_1	2026-11-26 08:34:54.766462
371	REGISTERED	ftpi21	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/158.0.0.0 Safari/537.36	id_number=2413-1234	2026-12-01 02:19:10.395655
372	OTP_SENT	ftpi21	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/158.0.0.0 Safari/537.36	purpose=register expires_in=4min	2026-12-01 02:19:10.395661
376	LOGIN_FAILED	ftpi21	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/158.0.0.0 Safari/537.36	failures=3	2026-12-01 02:20:19.803812
377	LOCKOUT_TIER_1	ftpi21	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/158.0.0.0 Safari/537.36	failures=3	2026-12-01 02:20:19.803819
378	ALERT_EMAIL_SENT	ftpi21	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/158.0.0.0 Safari/537.36	LOCKOUT_TIER_1	2026-12-01 02:20:19.803821
379	LOGIN_SUCCESS	admin@cabago.ph	4	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/158.0.0.0 Safari/537.36	role=admin otp_skipped	2026-12-01 03:39:50.586333
385	LOGIN_SUCCESS	admin@cabago.ph	4	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/158.0.0.0 Safari/537.36	role=admin otp_skipped	2026-12-01 04:28:11.17176
390	LOGIN_SUCCESS	admin@cabago.ph	4	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/158.0.0.0 Safari/537.36	role=admin otp_skipped	2026-12-01 08:41:33.688795
391	LOGIN_FAILED	admin12	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/158.0.0.0 Safari/537.36	failures=1	2026-12-01 08:41:52.174239
392	LOGIN_FAILED	admin12	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/158.0.0.0 Safari/537.36	failures=2	2026-12-01 08:45:00.921207
393	LOGIN_FAILED	admin12	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/158.0.0.0 Safari/537.36	failures=3	2026-12-01 08:45:11.704311
394	LOCKOUT_TIER_1	admin12	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/158.0.0.0 Safari/537.36	failures=3	2026-12-01 08:45:11.704323
\.


--
-- Data for Name: addresses; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.addresses (id, user_id, label, street, apt, barangay, city, is_default, created_at, landmark) FROM stdin;
14	25	Home	M.R. Palma Street	Purok 2	Poblacion 2	Cabadbaran City	t	2026-12-03 23:04:35.775206	near 7-Eleven
15	26	Home	M.R. Palma Street	Purok 2	Poblacion 2	Cabadbaran City	t	2026-12-03 23:04:37.224402	beside the barangay hall
\.


--
-- Data for Name: alembic_version; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.alembic_version (version_num) FROM stdin;
b7e2c4a19f30
\.


--
-- Data for Name: app_settings; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.app_settings (key, value) FROM stdin;
delivery_mode	flat
service_fee	45.00
rider_payout	30.00
order_pickup_timeout_min	30
order_accept_timeout_min	180
\.


--
-- Data for Name: audit_logs; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.audit_logs (id, actor_user_id, action, resource_type, resource_id, detail, created_at) FROM stdin;
1	\N	order.auto_cancelled	order	13	accept_by deadline passed	2026-11-11 15:38:12.880484
2	\N	order.auto_cancelled	order	19	accept_by deadline passed	2026-11-15 15:42:25.375855
3	\N	order.auto_cancelled	order	20	accept_by deadline passed	2026-11-25 03:52:38.112466
4	\N	order.auto_cancelled	order	21	accept_by deadline passed	2026-11-25 04:14:01.744149
5	4	barangay.coverage_updated	barangay	31	Mabini; fee 29.00 -> 29	2026-11-26 02:04:14.823853
6	4	barangay.coverage_updated	barangay	31	Mabini; deliverable -> deliverable	2026-11-26 02:04:14.894419
7	4	barangay.coverage_updated	barangay	33	Antonio Luna; fee 29.00 -> 29	2026-12-01 04:28:46.580144
8	4	barangay.coverage_updated	barangay	33	Antonio Luna; deliverable -> deliverable	2026-12-01 04:28:46.82068
\.


--
-- Data for Name: barangays; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.barangays (id, name, delivery_fee, is_deliverable) FROM stdin;
1	Bay-ang	29.00	t
13	Calamba	29.00	t
17	Katugasan	29.00	t
18	Kauswagan	29.00	t
23	Puting Bato	29.00	t
24	Poblacion 1	29.00	t
25	Poblacion 2	29.00	t
26	Poblacion 3	29.00	t
29	Sanghan	29.00	t
31	Mabini	29.00	t
33	Antonio Luna	29.00	t
34	Bayabas	29.00	t
35	Caasinan	29.00	t
36	Cabinet	29.00	t
37	Calibunan	29.00	t
38	Comagascas	29.00	t
39	Concepcion	29.00	t
40	Del Pilar	29.00	t
41	La Union	29.00	t
42	Mahaba	29.00	t
43	Poblacion 4	29.00	t
44	Poblacion 5	29.00	t
45	Poblacion 6	29.00	t
46	Poblacion 7	29.00	t
47	Poblacion 8	29.00	t
48	Poblacion 9	29.00	t
49	Poblacion 10	29.00	t
50	Poblacion 11	29.00	t
51	Poblacion 12	29.00	t
52	Soriano	29.00	t
53	Tolosa	29.00	t
\.


--
-- Data for Name: cart_items; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.cart_items (id, cart_id, menu_item_id, quantity) FROM stdin;
\.


--
-- Data for Name: carts; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.carts (id, user_id, restaurant_id, promo_code, updated_at) FROM stdin;
\.


--
-- Data for Name: categories; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.categories (id, name, icon, is_active, sort_order) FROM stdin;
1	all	🔥	t	0
2	burgers	🍔	t	1
3	pizza	🍕	t	2
4	healthy	🥗	t	3
5	asian	🥬	t	4
6	desserts	🍰	t	5
\.


--
-- Data for Name: deliveries; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.deliveries (id, order_id, rider_id, status, picked_up_at, delivered_at, created_at) FROM stdin;
\.


--
-- Data for Name: delivery_modes; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.delivery_modes (restaurant_id, mode) FROM stdin;
\.


--
-- Data for Name: favorites; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.favorites (user_id, restaurant_id, created_at) FROM stdin;
\.


--
-- Data for Name: ip_blocks; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.ip_blocks (id, ip_address, failures, blocked_until, created_at) FROM stdin;
10	::1	3	2026-12-01 08:45:11.68982	2026-12-01 08:45:11.68982
11	203.0.113.20	12	2026-12-02 23:06:30.174408	2026-12-01 23:06:30.174408
12	203.0.113.21	13	2026-12-02 23:07:30.174408	2026-12-01 23:07:30.174408
13	203.0.113.22	14	2026-12-02 23:08:30.174408	2026-12-01 23:08:30.174408
14	203.0.113.23	15	2026-12-02 23:09:30.174408	2026-12-01 23:09:30.174408
\.


--
-- Data for Name: login_attempts; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.login_attempts (id, username, failures, locked_until, last_ip, updated_at) FROM stdin;
23	ISRAELPI	3	2026-11-26 02:06:32.03969	::1	2026-11-26 02:06:11.039684
26	admin12	3	2026-12-01 08:45:32.687547	::1	2026-12-01 08:45:11.687531
\.


--
-- Data for Name: menu_items; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.menu_items (id, restaurant_id, name, description, price, calories, image_url, tag, is_bestseller, is_available, created_at) FROM stdin;
1	1	Salmon sunshine bowl	Lemon rice · citrus glaze	245.00	620	https://images.unsplash.com/photo-1546069901-ba9599a7e63c?auto=format&fit=crop&w=800&q=60	BESTSELLER	t	t	2026-10-25 07:42:10.795854
2	1	Harvest crunch salad	Crisper greens · citrus vinaigrette	195.00	430	https://images.unsplash.com/photo-1540189549336-e6e99c3679fe?auto=format&fit=crop&w=800&q=60	FRESH PICK	f	t	2026-10-25 07:42:10.798768
3	1	Homemade lemonade	Fresh · 16oz	65.00	110	\N	\N	f	t	2026-10-25 07:42:10.80069
4	2	Double smash burger	Smashed patties · secret sauce · fries	189.00	720	https://images.unsplash.com/photo-1568901346375-23c9450c58cd?auto=format&fit=crop&w=800&q=60	COMFORT PICK	t	t	2026-10-25 07:42:10.803614
5	2	Crinkle-cut fries	Golden, salted, addictive	89.00	340	\N	\N	f	t	2026-10-25 07:42:10.805329
6	2	Cookies & cream shake	Hand-mixed · 12oz	95.00	380	\N	\N	f	t	2026-10-25 07:42:10.806881
7	3	Wood-fired margherita	San Marzano · fior di latte	225.00	580	https://images.unsplash.com/photo-1574071318508-1cdbab80d002?auto=format&fit=crop&w=800&q=60	LOCAL ITALIAN	t	t	2026-10-25 07:42:10.809168
8	3	Burrata rigatoni	Pan-seared · burrata crown	285.00	610	https://images.unsplash.com/photo-1546069901-ba9599a7e63c?auto=format&fit=crop&w=800&q=60	CULT FAVE	f	t	2026-10-25 07:42:10.810547
9	4	Pork BBQ platter	10 sticks · atchara + rice	180.00	640	\N	BESTSELLER	t	t	2026-10-25 07:42:10.813163
10	4	Tapsilog breakfast	Marinated beef · garlic rice · egg	120.00	550	\N	ALL-DAY SILSI	f	t	2026-10-25 07:42:10.814799
11	5	Leche flan cake slice	Caramelized · very creamy	90.00	320	\N	TOP PICK	t	t	2026-10-25 07:42:10.817121
12	5	Brown sugar milk tea	Minimal sugar · pearls	85.00	280	\N	\N	f	t	2026-10-25 07:42:10.818637
\.


--
-- Data for Name: notifications; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.notifications (id, user_id, title, body, order_id, is_read, created_at) FROM stdin;
\.


--
-- Data for Name: order_items; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.order_items (id, order_id, menu_item_id, quantity, unit_price, name_snapshot) FROM stdin;
27	26	1	1	245.00	Salmon sunshine bowl
28	26	2	1	195.00	Harvest crunch salad
29	26	3	1	65.00	Homemade lemonade
\.


--
-- Data for Name: order_status_history; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.order_status_history (id, order_id, status, note, created_at) FROM stdin;
85	26	delivered	Enjoyed 7 days ago — reorder any time.	2026-12-03 23:04:37.297067
\.


--
-- Data for Name: orders; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.orders (id, user_id, restaurant_id, address_id, status, subtotal, delivery_fee, service_fee, discount, total, promo_code, payment_method, customer_note, placed_at, delivered_at, idempotency_key, cancel_reason, accept_by, customer_allergies, customer_cuisine_preference, customer_delivery_landmark) FROM stdin;
26	25	1	\N	delivered	505.00	0.00	45.00	126.25	423.75	LUNCHLOVE	cod	\N	2026-12-03 23:04:37.256976	\N	\N	\N	\N	\N	\N	\N
\.


--
-- Data for Name: otp_codes; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.otp_codes (id, code_hash, purpose, target, user_id, expires_at, attempts, used_at, created_at) FROM stdin;
3	$2b$12$FAzIMgXTbBv0EM7ridls9.UVfjbeZwPUTPr/uFjYQw5Ekf0.GlwcO	login	owner@cabago.ph	2	2026-11-11 15:26:38.856528	0	2026-11-11 15:22:39.226838	2026-11-11 15:22:38.857323
4	$2b$12$TKxw1ta.Vb5nrnpnG0y2WeTK2Ks.loeMVpMY4JF7KTxPAB63uQXim	login	rider@cabago.ph	3	2026-11-11 15:26:39.934417	0	2026-11-11 15:22:40.240955	2026-11-11 15:22:39.935082
5	$2b$12$inS.03mo2HEVB7M/.NAQT.H4g4N9C30jiGF7/CGN21VMiy7R6WZqa	login	admin@cabago.ph	4	2026-11-11 15:26:40.814514	0	2026-11-11 15:22:41.124954	2026-11-11 15:22:40.81535
7	$2b$12$eU/V9LJvWS28wmyfYDwAmuua4KOQhEfN50RLdOxXWyUKDvmqBsMgG	login	owner@cabago.ph	2	2026-11-11 15:27:07.94539	0	2026-11-11 15:23:08.316479	2026-11-11 15:23:07.946043
8	$2b$12$h.k5SvF3aBwPvMTFVTyjTOGnXvkaysVUPpakz6XtUbqxsnFll/.IO	login	rider@cabago.ph	3	2026-11-11 15:27:09.003934	0	2026-11-11 15:23:09.325654	2026-11-11 15:23:09.004378
9	$2b$12$7fFV0lF9anmJxFg8E17ZMudFvr7WB3/mz3mVqAeOZqA.n2xf7I05u	login	admin@cabago.ph	4	2026-11-11 15:27:09.887428	0	2026-11-11 15:23:10.207464	2026-11-11 15:23:09.894561
11	$2b$12$Dsn4cOy9Z05veDQJg5i/xOSRKEfAkbntpzuSihcraiMPf3WAPdC6i	login	owner@cabago.ph	2	2026-11-11 15:27:58.430688	0	2026-11-11 15:23:58.720835	2026-11-11 15:23:58.431506
12	$2b$12$HvAtPrBdAjBiKYYD2CAMKu6tNb55idMuUj2GhDawEUYU5YbA1kykq	login	rider@cabago.ph	3	2026-11-11 15:27:59.275687	0	2026-11-11 15:23:59.558578	2026-11-11 15:23:59.276175
13	$2b$12$amzcsYVxz5/QqWns.2BHKuP/2YmCPrltEIyLcj2LHuFtIz7efAmCa	login	admin@cabago.ph	4	2026-11-11 15:28:00.121277	0	2026-11-11 15:24:00.401969	2026-11-11 15:24:00.121983
15	$2b$12$VTs..YeuwBFS1yyOMXVoNel0ec762X5LBqVKdbM7G62Xx9nnZin9e	login	owner@cabago.ph	2	2026-11-11 15:28:46.521706	0	2026-11-11 15:24:46.888438	2026-11-11 15:24:46.5224
16	$2b$12$Oyiap7aABz8NoIzckAs5xeSAapftGCP.HwkgOZuhNtLwx1ZKKgswy	login	rider@cabago.ph	3	2026-11-11 15:28:47.609604	0	2026-11-11 15:24:47.987923	2026-11-11 15:24:47.610974
17	$2b$12$GUnh9/oC6DA5od12edQxEuq0885YAFph9ipFLLg1rd/96cLqNrNoW	login	admin@cabago.ph	4	2026-11-11 15:28:48.710922	0	2026-11-11 15:24:49.059808	2026-11-11 15:24:48.711736
19	$2b$12$kp1hFmyMSmkJaQGmV7jBeO7DwmIQVg1rMYV.eb3SEIFfO9rZT2xqO	login	owner@cabago.ph	2	2026-11-11 15:29:08.953914	0	2026-11-11 15:25:09.322211	2026-11-11 15:25:08.954634
20	$2b$12$/DClBSGDWTRvW/vhpiP74.VfuJz8zb.ORuZz1bz3PkMgdhWUmpEjq	login	rider@cabago.ph	3	2026-11-11 15:29:09.92146	0	2026-11-11 15:25:10.234117	2026-11-11 15:25:09.922273
21	$2b$12$DrC70yUDeZyTyoHDiZqDRO9Vyr2CEGxguDuJ3rUKEilFKMzrA4f8W	login	admin@cabago.ph	4	2026-11-11 15:29:10.894559	0	2026-11-11 15:25:11.2053	2026-11-11 15:25:10.895358
22	$2b$12$lbloxbLFmpdK2r0A85rRYeuxUkR6ZJu4fje3tgthH/U5mcTvWWWCe	login	rider@cabago.ph	3	2026-11-11 15:29:30.493366	0	2026-11-11 15:25:30.879352	2026-11-11 15:25:30.495322
24	$2b$12$kpH3fRewi04TjOr/ooP3Oelmn3qZSzN7MXGKr71zQ0DZBL3jUCGKO	login	owner@cabago.ph	2	2026-11-11 15:30:36.900422	0	2026-11-11 15:26:37.265352	2026-11-11 15:26:36.901094
25	$2b$12$aIyUrDRKSLi8pv60xX4gC.91eRHUY6Uu7BHVLVAd.3iyrmXXfwbdO	login	rider@cabago.ph	3	2026-11-11 15:30:37.966586	0	2026-11-11 15:26:38.331945	2026-11-11 15:26:37.967231
26	$2b$12$ct7ySNvUvUhfUjuw12nwDuMS9QV93ft9WWiTh4TRDnbjMAVZqngUG	login	admin@cabago.ph	4	2026-11-11 15:30:39.04292	0	2026-11-11 15:26:39.404693	2026-11-11 15:26:39.043639
28	$2b$12$daXvoZzRXXIvbJ/ePGiEa.PBYdibJtzdfsPEhgHEDYz5aBZROX2m2	login	owner@cabago.ph	2	2026-11-11 15:31:47.322115	0	2026-11-11 15:27:47.682139	2026-11-11 15:27:47.322624
29	$2b$12$QVt1Bl2P/upcex3ycRm4yOYCLuE8Egxmfuh90CAvRkGPu5l.KS2oK	login	rider@cabago.ph	3	2026-11-11 15:31:48.426426	0	2026-11-11 15:27:48.801921	2026-11-11 15:27:48.427022
30	$2b$12$oheLZOdw/vTWQ7c.UBYOYOE/X075mzYt3BaMVtZSSV489u0BPqDFq	login	admin@cabago.ph	4	2026-11-11 15:31:49.527546	0	2026-11-11 15:27:49.811874	2026-11-11 15:27:49.528001
32	$2b$12$MDFVP4dvA.QUUhHXIj4ECuehixHa28zA8pPjEPaf8tuiOluV5DKeO	login	admin@cabago.ph	4	2026-11-11 16:35:15.106836	0	2026-11-11 16:31:15.358502	2026-11-11 16:31:15.107285
34	$2b$12$FyUoX.gJTXbiZaNbioZUnOS7T2tCbfVOVsUI2.0DYwkYio1O4f6WC	login	owner@cabago.ph	2	2026-11-12 14:05:33.099805	0	2026-11-12 14:01:33.323572	2026-11-12 14:01:33.10028
35	$2b$12$2EhNTB8oQ7CHOU4L4Wp.gu.4RETvp8hx2sWmCWtEBMmtu3.ljCjnu	login	rider@cabago.ph	3	2026-11-12 14:05:33.774284	0	2026-11-12 14:01:34.002339	2026-11-12 14:01:33.774667
36	$2b$12$kPy8.dhU9Xx5q8QTyTP7b.w.SxOFXyJu3sYUmmcKjSJXdfNpFN4Zq	login	admin@cabago.ph	4	2026-11-12 14:05:34.446929	0	2026-11-12 14:01:34.677181	2026-11-12 14:01:34.447468
48	$2b$12$WxeCBjyIbOLrEQUDxeL5x.FwTZhuE4HnmXQZTw0wwkNDxDOcn/7CO	login	admin@cabago.ph	4	2026-11-14 04:53:57.749815	0	2026-11-14 04:53:05.182393	2026-11-14 04:52:57.75035
49	$2b$12$TMJTEfqkpnfSAZyWBDnEqeg0NVP1X9d1ARdryH6lrmj47nlt9Qr8W	login	admin@cabago.ph	4	2026-11-15 13:58:07.090462	0	2026-11-15 13:57:09.600386	2026-11-15 13:57:07.092271
51	$2b$12$9wcoicxzABdF1UWXePdzMeOujzWV/mejMgwdYPIgujK9JUBiPFpFW	login	rider@cabago.ph	3	2026-11-15 15:06:48.036859	0	2026-11-15 15:06:03.102855	2026-11-15 15:05:48.055557
52	$2b$12$r275El3//UN0pvYPSK/N.epW3PBs8P.rMFKh8uqOBVy9J3kV.o6Tq	login	owner@cabago.ph	2	2026-11-15 15:09:45.04215	0	2026-11-15 15:09:00.899141	2026-11-15 15:08:45.042789
54	$2b$12$XGEcTYtAKxkS8YmZHgl5deBXKqza8gtVREHZpSl4xHTmxyuwOX8qW	login	admin@cabago.ph	4	2026-11-19 01:28:59.474403	0	2026-11-19 01:29:47.410378	2026-11-19 01:27:59.475857
55	$2b$12$SGpdkIx.1mbOqLpWiKeTg.V0ChOEOrweXlGT0z9x/A9eqfU2o3Qj6	login	admin@cabago.ph	4	2026-11-19 01:30:47.605844	0	2026-11-19 01:49:30.417594	2026-11-19 01:29:47.608958
56	$2b$12$q5VDU6HHJ8cy3zuypyh6D.sS0VxKkwtSbA9tqzublcM.Sz2hNOlh6	login	admin@cabago.ph	4	2026-11-19 01:50:32.912642	0	2026-11-19 02:02:06.242895	2026-11-19 01:49:32.913548
57	$2b$12$OhWltHQ/yultpvzy/j3MgOeel.AnV06C5NaMwSmmGWibsk6bQ5IUO	login	israel.panamogan+admin01@csucc.edu.ph	4	2026-11-19 06:26:40.127507	0	2026-11-19 06:26:15.591446	2026-11-19 06:25:40.129026
61	$2b$12$9L7tJ40/zbI5vhnnPLGJ3OoHx6VcvQjaawgKlFYz0RMZ54t7eX8HC	login	israel.panamogan+admin01@csucc.edu.ph	4	2026-11-24 23:53:28.157866	0	2026-11-25 00:15:35.319595	2026-11-24 23:52:28.161573
62	$2b$12$55CZU.VR/EOm.9ZnMLtDsOrvARUkaw4Iz8HmsvKF4/ADiNIKqjNZm	login	israel.panamogan+admin01@csucc.edu.ph	4	2026-11-25 00:16:35.51464	0	2026-11-25 01:51:47.345943	2026-11-25 00:15:35.517302
63	$2b$12$lEVNLf6/mtKY7AF7ulI3mOhjL6Ugj/Ad52iYyvnMKUct/211CiUGS	login	israel.panamogan+admin01@csucc.edu.ph	4	2026-11-25 01:52:47.691012	0	2026-11-25 01:51:58.664865	2026-11-25 01:51:47.746736
64	$2b$12$DfQTwNh77nmAO0wQXLRtKeoqsNjDzTNK.LHVXwxORAa4oLPvJg2lS	login	admin@cabago.ph	4	2026-11-25 02:03:16.139059	0	2026-11-25 02:02:20.079912	2026-11-25 02:02:16.140399
65	$2b$12$U/f5rOS9oCPoZLivzjGZ5urY5O/6.Ohu1kedNIw0Ujr7jmLqWi8Ty	login	admin@cabago.ph	4	2026-11-25 02:25:36.459689	0	2026-11-25 02:28:47.279147	2026-11-25 02:24:36.460259
66	$2b$12$FDpoSxlhgfbM6FyWih1JROLuFfouOjgIXv4Yl0Yury0HeveKo2ELe	login	admin@cabago.ph	4	2026-11-25 02:29:47.472856	0	2026-11-25 02:30:38.204956	2026-11-25 02:28:47.480997
67	$2b$12$1MBtwBbxbVhy5tr0c3xbgOZ77KtIxeZKYUmcgMEG0coqDwHYC3YSq	login	admin@cabago.ph	4	2026-11-25 02:31:38.394557	0	\N	2026-11-25 02:30:38.395451
68	$2b$12$LVJxifIqONltFrN9u1t2Le88b5hh2C7/koDpWImZ8WKJ538iQkaJC	login	owner@cabago.ph	2	2026-11-25 03:01:10.214007	0	2026-11-25 03:03:09.472841	2026-11-25 03:00:10.215468
69	$2b$12$izeHDCZp5l90SJcA2iceSecTJMShKrUfA9YqCZUyRpDjsEdyFsena	login	owner@cabago.ph	2	2026-11-25 03:04:09.667434	0	\N	2026-11-25 03:03:09.669949
71	$2b$12$aG9OSOg35E.8/1i9nVZBl.JAFOiKXpywzbex9SiKx2xpU3.ADmfnO	login	hibikitsukigima+owner@gmail.com	2	2026-11-25 04:12:52.738033	0	2026-11-25 04:12:16.25148	2026-11-25 04:11:52.7448
73	$2b$12$acFvwlikCP29IUDoAv.kt.1Q1ZXbs4iIhDGQZG6OMQq/CUzrjjkiS	login	hibikitsukigima+owner@gmail.com	2	2026-11-25 06:14:21.512163	0	2026-11-25 06:13:40.880124	2026-11-25 06:13:21.513351
76	$2b$12$la7UEcvodVVbApo7Gp0ja.a1qjuqBagQn.oeoexlkkzGsjvYF6Ak6	login	hibikitsukigima+owner@gmail.com	2	2026-11-25 06:25:00.762195	0	2026-11-25 06:24:16.899676	2026-11-25 06:24:00.762647
77	$2b$12$QonGnkIwE1wBdnQYso3TnOD4y9aWko4HL0onKDGjg1PI1rpvaKLVS	login	hibikitsukigima+owner@gmail.com	2	2026-11-25 06:32:20.680634	0	2026-11-25 06:44:04.00104	2026-11-25 06:31:20.681842
78	$2b$12$Y4BzX2oON5CmW0A1HdRcdecnKxBaPxZESoYoJMVSrA11hQJHtGS6.	login	hibikitsukigima+owner@gmail.com	2	2026-11-25 06:45:04.193242	1	2026-11-25 06:44:32.878139	2026-11-25 06:44:04.195119
94	$2b$12$DNl3p6hxxXkhEjgSBLjOaeBYV1VQV7Pr9/v8JeuJoFCalLNfY76ve	login	hibikitsukigima+owner@gmail.com	2	2026-11-25 10:33:44.7031	0	2026-11-25 10:31:21.614793	2026-11-25 10:29:44.703616
95	$2b$12$vyY/VlKuxQNYkQe9.puKoOtIw5stFggXwfL0eT9ba8qIF2/eayN3S	login	hibikitsukigima+owner@gmail.com	2	2026-11-25 10:35:21.945208	0	2026-11-25 10:31:37.406467	2026-11-25 10:31:21.947407
98	$2b$12$D6orVXXHcVddScTsQi6VIuVwh.FtP3V4KKWIe.qaHasYNPAyMS6rm	login	hibikitsukigima+owner@gmail.com	2	2026-11-25 15:11:43.887198	0	2026-11-25 15:08:01.496801	2026-11-25 15:07:43.887844
\.


--
-- Data for Name: password_history; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.password_history (id, user_id, password_hash, created_at) FROM stdin;
16	25	$2b$12$BO5xWbbDCNhOGGQekHv25urIXqRaLWrXdXgwGd9GpdoqLiYW/YRYS	2026-11-28 23:06:30.174408
17	26	$2b$12$TsHY/.g.6Q1GkR4dfgUVjOE9bznIZq6YCYec.BsHFU/JKWkCV4GBy	2026-11-29 23:06:30.174408
18	25	$2b$12$al3md5.3PefapnC/iXRC8ezQY5SFvrAgUCfVkWCjFNBJ4mEsaCyAW	2026-11-30 23:06:30.174408
19	26	$2b$12$6rrmPqMVqnGU/5FI6oZ0meru95fEmOG8YOLGlI5OqBW/SHnZ0p9X.	2026-12-01 23:06:30.174408
20	25	$2b$12$X345oJOqhdtAgamQ7PfeEuv5.y6nCxSJq.x297YH2cw2fNTZ.OIUi	2026-12-02 23:06:30.174408
\.


--
-- Data for Name: payments; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.payments (id, order_id, method, status, amount, reference_no, created_at) FROM stdin;
24	26	cod	paid	423.75	\N	2026-12-03 23:04:37.320273
\.


--
-- Data for Name: promo_codes; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.promo_codes (code, discount_type, discount_value, min_order, is_active, description, times_used, expires_at, max_uses) FROM stdin;
LUNCHLOVE	percent	25.00	500.00	t	Save 25% on lunch orders of ₱500+	0	\N	\N
HELLOCABA	fixed	100.00	500.00	t	₱100 off your first order of ₱500+	0	\N	\N
\.


--
-- Data for Name: restaurants; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.restaurants (id, owner_user_id, name, category_id, cuisine, tags, description, image_url, badge, rating, rating_count, price_range, delivery_fee, delivery_time_min, delivery_time_max, is_featured, is_active, is_open, created_at, opening_hours, busy_extra_minutes) FROM stdin;
2	16	Bun & Beyond	2	American	American · Burgers · Comfort food	Smashed patties and crinkle fries, stacked high.	https://images.unsplash.com/photo-1568901346375-23c9450c58cd?auto=format&fit=crop&w=800&q=60	20% OFF YOUR FIRST ORDER	4.80	168	₱75–200	49.00	15	25	t	t	t	2026-10-25 07:42:10.780053	\N	0
3	17	Plazza Kitchen	3	Italian	Italian · Wood-fired Pizza · Pasta	Neapolitan pies straight from a wood-fired oven.	https://images.unsplash.com/photo-1574071318508-1cdbab80d002?auto=format&fit=crop&w=800&q=60	A NEIGHBORHOOD CLASSIC	4.90	312	₱200–450	0.00	25	35	t	t	t	2026-10-25 07:42:10.782108	\N	0
4	18	Kaon sa Cabadbaran	5	Filipino	Filipino · BBQ · Silog Plates	Homegrown Caraga flavors: pork BBQ, silog plates, and halo-halo.	https://images.unsplash.com/photo-1504674900247-0877df9cc836?auto=format&fit=crop&w=800&q=60	MOST ORDERED ON CUSAYS	4.70	95	₱60–180	35.00	20	35	f	t	t	2026-10-25 07:42:10.784081	\N	0
5	19	Cabadbaran Sweet Spot	6	Filipino	Desserts · Milk tea · Cakes	Sweet liveable desserts: leche flan cakes, milk tea, and kakanin.	https://images.unsplash.com/photo-1488477181946-6428a0291777?auto=format&fit=crop&w=800&q=60	SWEET DEALS	4.80	120	₱50–160	29.00	15	30	f	t	t	2026-10-25 07:42:10.786828	\N	0
1	2	The Good Bowl	4	Filipino	Healthy · Bowls · Feel-good food	Feel-good bowls made with market-fresh ingredients.	http://localhost:8000/uploads/restaurants/676395c3da814007bcdd1c1e411d104d.png	LOCAL FAVORITE	5.00	7	₱65–250	0.00	20	30	t	t	t	2026-10-25 07:42:10.775733	\N	0
\.


--
-- Data for Name: reviews; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.reviews (id, order_id, user_id, restaurant_id, rating, comment, created_at) FROM stdin;
\.


--
-- Data for Name: riders; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.riders (id, user_id, vehicle, plate_number, license_no, is_available, created_at, cash_remitted) FROM stdin;
1	3	Motorcycle	AGN-4321	\N	t	2026-10-25 07:42:11.609195	290.00
\.


--
-- Data for Name: roles; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.roles (id, name) FROM stdin;
1	customer
2	restaurant
3	rider
4	admin
\.


--
-- Data for Name: security_answers; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.security_answers (id, user_id, question_number, answer_hash, created_at) FROM stdin;
4	2	5	$2b$12$y04z9Kq002n9FFZMBXzvg.z9lz6znjtEO7rqWIY8WbRcsWnKj/h4i	2026-11-11 06:19:59.626611
5	2	8	$2b$12$jmLlmnnTkJGhWum.b53pW.AwOnCgtQG.1DaLQWpo48tCetM5M4MVa	2026-11-11 06:19:59.626617
6	2	2	$2b$12$Ahem.Re2VSGiGiWx53MXd.rGcgdHy6zDVcKXEiVG9PuAQ/BFaLaDm	2026-11-11 06:19:59.626618
7	3	5	$2b$12$CloVH6JPCKu9RhSZ/nznAON.M2Bb3jgxSfPNg0ceAV5AVONaHR2MK	2026-11-11 06:20:00.407042
8	3	8	$2b$12$0ORCABFnJOvNEVZuDCMrTu/c3ThlNMiI.ait60v7VlKeHoQyN19J2	2026-11-11 06:20:00.407049
9	3	2	$2b$12$1Atyy.vmKRjJiagdQOryp.aiti760V/LOo2LB3B4UaQWfYZUYhqz6	2026-11-11 06:20:00.407051
10	4	5	$2b$12$c2Xeq3xkFgMhZevZEsJ0D.7EcgxsSvMl13yuX90wDIWlvIe1Nvmki	2026-11-11 06:20:01.186327
11	4	8	$2b$12$obXIJiHuZbRKlJtFEsLsoOyQEhk6su7y5yRyHPsYUF6vQb9CWXAzG	2026-11-11 06:20:01.18635
12	4	2	$2b$12$4OHaqlAaLQ6dyBMbMJNJi.CbiH42P7jfbhb8/Ct6DWJuUZhTdUFuO	2026-11-11 06:20:01.186352
31	16	5	$2b$12$ibhOwa64nQL0lyhhbSX/xOhrrWdR4UNNgzwzcqZQKSziHMwuTYQR.	2026-11-25 03:32:16.990692
32	16	8	$2b$12$Rtsy08JNwEgKLjc8V2LhH.PD/PhScOKxaRNmzjS.hqPV.rvUJms2m	2026-11-25 03:32:16.9907
33	16	2	$2b$12$VTKn2J3l3KsPSr2VZkTKu.eVu7/lNWmfjRkDAug..ckVjXbOFnrsa	2026-11-25 03:32:16.990702
34	17	5	$2b$12$AErCQLJ1x.feXBN.oAQVnOngodW.6h2yH2p.5c/slYgdYgfgzzdvO	2026-11-25 03:32:18.35294
35	17	8	$2b$12$4AhMU1LJ5zfoFGqjnOl0WemgT.Sox.R9HPPYOtubTbW9gm2z50ovi	2026-11-25 03:32:18.352966
36	17	2	$2b$12$GntUtaY7PHTO0GCYa6AuRujdWuDG8BnLGWkKhk3gJpXnfCvGiSKf.	2026-11-25 03:32:18.352968
37	18	5	$2b$12$kOOnyc/oOdRKQpXOA5mBIe6tIlyKIo1TKgwvLm5MN/ukd.JOtC84m	2026-11-25 03:32:19.742303
38	18	8	$2b$12$ngrBl1Gb.V5kQYt4ujCwJe/IEnx2En94jIwWeiHvPy6TL2JNkAYhS	2026-11-25 03:32:19.742309
39	18	2	$2b$12$ywtIHBCi4CCnNIQ48QxiA.ostegxrLAK5k3J1EgDPoLCx9xZVzgVS	2026-11-25 03:32:19.74231
40	19	5	$2b$12$VUk9klYLmL.Lk6rptEvoeemLg1ndaQPRJntuQ0cx70xEmf7uPvlfm	2026-11-25 03:32:21.070069
41	19	8	$2b$12$aMcqmXM.nNgn00zvnSpnpeU6zB0UCWThuqUsCwinQsng.RzM5xnQO	2026-11-25 03:32:21.070076
42	19	2	$2b$12$OjPvYur7Oxzhe8J8i4Jps.XOQNO8wnXVcGqqw/S6UTCaDdKV0y7ZO	2026-11-25 03:32:21.070077
55	25	5	$2b$12$MHHdWPFTzHXLdj6yF9GGveNg.Y8Wvz3ujKf6VZv1ynJ.smBrD/DEO	2026-12-03 23:04:35.752553
56	25	8	$2b$12$9WX7T.E3k3Fgg2aLwTMQD.rBZqIbNucOAx9zhFg51CqQkvHE7VFaK	2026-12-03 23:04:35.752563
57	25	2	$2b$12$XVz8CeDzYz3C76dUT2N.Futu77o8pSJd.YgOcu89DD9V53pNlZEVK	2026-12-03 23:04:35.752564
58	26	5	$2b$12$YvIU27f5NrHVYCcNmOtwVO/kzAx4KMnN.2dgrXRw4pAnKF/o7K6gG	2026-12-03 23:04:37.211938
59	26	8	$2b$12$Y9cErsbGam.7bioxOEhQUOInWAghKlDckOe6IXnTxLK8tF1jY4Kpe	2026-12-03 23:04:37.211946
60	26	2	$2b$12$vUs.7I9IRE2lIRxu8LgCgui.EnMFHbHnewVOdCRq1IyQM035M5LYC	2026-12-03 23:04:37.211947
\.


--
-- Data for Name: security_flags; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.security_flags (id, pattern, severity, target, summary, details, flag_date, created_at) FROM stdin;
1	IP_OVER_THRESHOLD	high	203.0.113.10	12 failed logins from one IP in 10 minutes	Submission evidence row: documentation-range IP, no live block.	2026-12-03 17:06:30.174408	2026-12-03 17:06:30.174408
2	ACCOUNT_TARGETED	high	customer01	Failures from three different IPs	Submission evidence row: synthetic security flag.	2026-12-03 18:06:30.174408	2026-12-03 18:06:30.174408
3	OTP_GUESSING	medium	customer02	5 failed OTP entries in 10 minutes	Submission evidence row: synthetic security flag.	2026-12-03 19:06:30.174408	2026-12-03 19:06:30.174408
4	IP_OVER_THRESHOLD	medium	203.0.113.11	15 failed logins from one IP in 10 minutes	Submission evidence row: documentation-range IP, no live block.	2026-12-03 20:06:30.174408	2026-12-03 20:06:30.174408
5	ACCOUNT_TARGETED	medium	owner01	Repeated failures across multiple IPs	Submission evidence row: synthetic security flag.	2026-12-03 21:06:30.174408	2026-12-03 21:06:30.174408
\.


--
-- Data for Name: users; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.users (id, full_name, email, phone, password_hash, role_id, is_active, created_at, id_number, username, first_name, middle_name, last_name, name_extension, birthdate, age, purok_street, address_barangay, address_city, address_province, address_country, zip_code, cuisine_preference, allergies, delivery_landmark, privacy_consent_at, email_verified_at, phone_ciphertext, phone_index) FROM stdin;
4	CabaGo Admin	admin@cabago.ph	+63•••••6780	$2b$12$vjRDqhT2AJiiWTwGRynUI.zklggpJT3TnrXcNXnJSi1VupUlyaUGG	4	t	2026-10-25 07:42:11.86454	\N	admin01	\N	\N	\N	\N	\N	\N	\N	\N	\N	\N	\N	\N	\N	\N	\N	2026-11-11 06:20:00.41002	2026-11-11 06:20:00.410005	E8VPb4ecfmvLmObwFG2fn-dJDQeATz70KwQRyrp3-FB7g0YvCPgy	3b9482c091d46c6acd95b98412a5a4909cbc539c8b8e1763c943a0c0038eeaa2
3	Rocky Patrolla	hibikitsukigima@gmail.com	+63•••••6782	$2b$12$uSJzGii8XaKuz.CBwzY7NO0HZLCHOqDzGBUbmgZqxLiLxcLvHIv/e	3	t	2026-10-25 07:42:11.598928	\N	rider01	\N	\N	\N	\N	\N	\N	\N	\N	\N	\N	\N	\N	\N	\N	\N	2026-11-11 06:19:59.648227	2026-11-11 06:19:59.64821	sKT3G4aUxnfMlKyAry3I2NB30_gNZbjq62BWITX5uQA8UYtakmmR	15015d68d7dae59e0da0fd32885b88dcaeac7d511c612288e2fe6c56b9e2ce13
16	Bianca Buns	owner2@cabago.ph	+63•••••6783	$2b$12$q6NlJ9qYtup8hj6VRiKQA.qegxsPAaOUnA6mwYzR8.EwfSPstH2o2	2	t	2026-11-25 03:32:15.973994	\N	owner02	Bianca	\N	Buns	\N	\N	\N	\N	\N	\N	\N	\N	\N	\N	\N	\N	2026-11-25 03:32:15.973335	2026-11-25 03:32:15.973329	fVXVSZzK9DR8SagRIN8W5yCYyhLI0fLj2OotquLbNUh43-pJIzrb	6637b48c368abbe82a77fc05e6843718173557eee0cbed893bd8c09cc9e844c9
17	Paolo Plazza	owner3@cabago.ph	+63•••••6784	$2b$12$vD1mvHXd3YoEN6y5YrlnMekavfnInS39PNnB4AOmS/MSnRyMtvoIS	2	t	2026-11-25 03:32:17.340903	\N	owner03	Paolo	\N	Plazza	\N	\N	\N	\N	\N	\N	\N	\N	\N	\N	\N	\N	2026-11-25 03:32:17.339994	2026-11-25 03:32:17.339985	mYBIIlEimrEzukADauEde_GqD8fVDrrxmcZ4gzvsKJ0mCLghogW8	afc513baf2853d904967fb8dea40e863715799ee63c6fe7a0d1171a8709111ee
18	Karlo Kaon	owner4@cabago.ph	+63•••••6785	$2b$12$kOxfIEG21DgR7eL1YwHxK.y6qqojOIGFtWZHv9lmmO0jM8n8a5W5i	2	t	2026-11-25 03:32:18.697452	\N	owner04	Karlo	\N	Kaon	\N	\N	\N	\N	\N	\N	\N	\N	\N	\N	\N	\N	2026-11-25 03:32:18.696514	2026-11-25 03:32:18.696504	rE-nQjrZ8utECcpsQ_frDIOabqxmN-MP1gSJOybCdKlCZs0PbMIb	54fd7b2a5588aaad93ced72d19f8f55a348a14e8588e771cc53e51d216943655
19	Sofia Sweet	owner5@cabago.ph	+63•••••6786	$2b$12$Qk5tOTSYLTcEWJq9aOOgXuT4VsxnUy.Sp7pGFhJ2.r6sV.YYoVhte	2	t	2026-11-25 03:32:20.098226	\N	owner05	Sofia	\N	Sweet	\N	\N	\N	\N	\N	\N	\N	\N	\N	\N	\N	\N	2026-11-25 03:32:20.097375	2026-11-25 03:32:20.097364	dmHX42b7DNc6kiI3zU1E6QmdILNkStDZZPYWB1v74QjxZD74IkWA	c58193fdfe87e95a9af839e114753b871dae88068ecdcbbe5fd5df1d10990c5d
2	Amber Goodbasket	hibikitsukigima+owner@gmail.com	+63•••••6781	$2b$12$YyjPWNZIDjc5zuIFoNj/h.q8ZZnDMZSQGTtZFjDn4ba4fyN.gItvu	2	t	2026-10-25 07:42:11.342649	\N	owner01	\N	\N	\N	\N	\N	\N	\N	\N	\N	\N	\N	\N	\N	\N	\N	2026-11-11 06:19:58.862172	2026-11-11 06:19:58.862153	-G8LeV1NaH7ybT88kXD2BoGPUtZH4jmtTi41b_4s_mqRauXoOJvD	0d7b3a6635dbea4f05ed694a414a46e0ee40dfcd5ea683bb124509b1d2beec51
25	Maria Clara Santos	hibikitsukigima+customer1@gmail.com	+63•••••6789	$2b$12$j1/FR/OhKgHhA.mnuSBH0uvwvCFf4ROE1lr9onlT7l7P.L2TG6.A6	1	t	2026-12-03 23:04:34.701229	\N	customer01	Maria	\N	Santos	\N	\N	\N	\N	\N	\N	\N	\N	\N	Filipino	Shellfish, Peanuts	near 7-Eleven	2026-12-03 23:04:34.697695	2026-12-03 23:04:34.697677	SctB8OJumyU1YYx4m4_jzv3LwBK8ggL5TsVj4hptJMvM54R0Vsnl	fa8ca7d80d6a1dbd36d238c47ba0f073624f4aa4fa6f1e799518ba48254d6c5a
26	Jose Protacio Rizal	hibikitsukigima+customer2@gmail.com	+63•••••6788	$2b$12$cSIU6UNaQ6RFxPTYPg9n7.XlmYM4a2qd5S7CeyMdDaY6sQSxxodee	1	t	2026-12-03 23:04:36.146736	\N	customer02	Jose	\N	Rizal	\N	\N	\N	\N	\N	\N	\N	\N	\N	Filipino	None	beside the barangay hall	2026-12-03 23:04:36.145743	2026-12-03 23:04:36.145734	aCbwzpYhb89S-Mj5i-82NBrYlHQUz39kHPA34r7qtkJFC5t697Rk	e544721e30597e6b40c9312396f03894237fa8e62fdb3ed2c4893140aea2ace4
\.


--
-- Name: activity_log_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.activity_log_id_seq', 394, true);


--
-- Name: addresses_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.addresses_id_seq', 15, true);


--
-- Name: audit_logs_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.audit_logs_id_seq', 8, true);


--
-- Name: barangays_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.barangays_id_seq', 53, true);


--
-- Name: cart_items_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.cart_items_id_seq', 29, true);


--
-- Name: carts_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.carts_id_seq', 7, true);


--
-- Name: categories_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.categories_id_seq', 6, true);


--
-- Name: deliveries_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.deliveries_id_seq', 12, true);


--
-- Name: ip_blocks_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.ip_blocks_id_seq', 14, true);


--
-- Name: login_attempts_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.login_attempts_id_seq', 26, true);


--
-- Name: menu_items_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.menu_items_id_seq', 12, true);


--
-- Name: notifications_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.notifications_id_seq', 41, true);


--
-- Name: order_items_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.order_items_id_seq', 29, true);


--
-- Name: order_status_history_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.order_status_history_id_seq', 85, true);


--
-- Name: orders_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.orders_id_seq', 26, true);


--
-- Name: otp_codes_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.otp_codes_id_seq', 104, true);


--
-- Name: password_history_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.password_history_id_seq', 20, true);


--
-- Name: payments_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.payments_id_seq', 24, true);


--
-- Name: restaurants_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.restaurants_id_seq', 5, true);


--
-- Name: reviews_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.reviews_id_seq', 8, true);


--
-- Name: riders_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.riders_id_seq', 1, true);


--
-- Name: roles_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.roles_id_seq', 4, true);


--
-- Name: security_answers_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.security_answers_id_seq', 60, true);


--
-- Name: security_flags_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.security_flags_id_seq', 5, true);


--
-- Name: users_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.users_id_seq', 26, true);


--
-- Name: activity_log activity_log_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.activity_log
    ADD CONSTRAINT activity_log_pkey PRIMARY KEY (id);


--
-- Name: addresses addresses_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.addresses
    ADD CONSTRAINT addresses_pkey PRIMARY KEY (id);


--
-- Name: alembic_version alembic_version_pkc; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.alembic_version
    ADD CONSTRAINT alembic_version_pkc PRIMARY KEY (version_num);


--
-- Name: app_settings app_settings_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.app_settings
    ADD CONSTRAINT app_settings_pkey PRIMARY KEY (key);


--
-- Name: audit_logs audit_logs_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.audit_logs
    ADD CONSTRAINT audit_logs_pkey PRIMARY KEY (id);


--
-- Name: barangays barangays_name_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.barangays
    ADD CONSTRAINT barangays_name_key UNIQUE (name);


--
-- Name: barangays barangays_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.barangays
    ADD CONSTRAINT barangays_pkey PRIMARY KEY (id);


--
-- Name: cart_items cart_items_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.cart_items
    ADD CONSTRAINT cart_items_pkey PRIMARY KEY (id);


--
-- Name: carts carts_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.carts
    ADD CONSTRAINT carts_pkey PRIMARY KEY (id);


--
-- Name: carts carts_user_id_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.carts
    ADD CONSTRAINT carts_user_id_key UNIQUE (user_id);


--
-- Name: categories categories_name_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.categories
    ADD CONSTRAINT categories_name_key UNIQUE (name);


--
-- Name: categories categories_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.categories
    ADD CONSTRAINT categories_pkey PRIMARY KEY (id);


--
-- Name: deliveries deliveries_order_id_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.deliveries
    ADD CONSTRAINT deliveries_order_id_key UNIQUE (order_id);


--
-- Name: deliveries deliveries_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.deliveries
    ADD CONSTRAINT deliveries_pkey PRIMARY KEY (id);


--
-- Name: delivery_modes delivery_modes_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.delivery_modes
    ADD CONSTRAINT delivery_modes_pkey PRIMARY KEY (restaurant_id);


--
-- Name: favorites favorites_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.favorites
    ADD CONSTRAINT favorites_pkey PRIMARY KEY (user_id, restaurant_id);


--
-- Name: ip_blocks ip_blocks_ip_address_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ip_blocks
    ADD CONSTRAINT ip_blocks_ip_address_key UNIQUE (ip_address);


--
-- Name: ip_blocks ip_blocks_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ip_blocks
    ADD CONSTRAINT ip_blocks_pkey PRIMARY KEY (id);


--
-- Name: login_attempts login_attempts_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.login_attempts
    ADD CONSTRAINT login_attempts_pkey PRIMARY KEY (id);


--
-- Name: menu_items menu_items_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.menu_items
    ADD CONSTRAINT menu_items_pkey PRIMARY KEY (id);


--
-- Name: notifications notifications_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.notifications
    ADD CONSTRAINT notifications_pkey PRIMARY KEY (id);


--
-- Name: order_items order_items_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.order_items
    ADD CONSTRAINT order_items_pkey PRIMARY KEY (id);


--
-- Name: order_status_history order_status_history_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.order_status_history
    ADD CONSTRAINT order_status_history_pkey PRIMARY KEY (id);


--
-- Name: orders orders_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.orders
    ADD CONSTRAINT orders_pkey PRIMARY KEY (id);


--
-- Name: otp_codes otp_codes_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.otp_codes
    ADD CONSTRAINT otp_codes_pkey PRIMARY KEY (id);


--
-- Name: password_history password_history_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.password_history
    ADD CONSTRAINT password_history_pkey PRIMARY KEY (id);


--
-- Name: payments payments_order_id_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.payments
    ADD CONSTRAINT payments_order_id_key UNIQUE (order_id);


--
-- Name: payments payments_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.payments
    ADD CONSTRAINT payments_pkey PRIMARY KEY (id);


--
-- Name: promo_codes promo_codes_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.promo_codes
    ADD CONSTRAINT promo_codes_pkey PRIMARY KEY (code);


--
-- Name: restaurants restaurants_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.restaurants
    ADD CONSTRAINT restaurants_pkey PRIMARY KEY (id);


--
-- Name: reviews reviews_order_id_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.reviews
    ADD CONSTRAINT reviews_order_id_key UNIQUE (order_id);


--
-- Name: reviews reviews_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.reviews
    ADD CONSTRAINT reviews_pkey PRIMARY KEY (id);


--
-- Name: riders riders_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.riders
    ADD CONSTRAINT riders_pkey PRIMARY KEY (id);


--
-- Name: riders riders_user_id_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.riders
    ADD CONSTRAINT riders_user_id_key UNIQUE (user_id);


--
-- Name: roles roles_name_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.roles
    ADD CONSTRAINT roles_name_key UNIQUE (name);


--
-- Name: roles roles_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.roles
    ADD CONSTRAINT roles_pkey PRIMARY KEY (id);


--
-- Name: security_answers security_answers_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.security_answers
    ADD CONSTRAINT security_answers_pkey PRIMARY KEY (id);


--
-- Name: security_flags security_flags_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.security_flags
    ADD CONSTRAINT security_flags_pkey PRIMARY KEY (id);


--
-- Name: security_answers uq_answer_user_question; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.security_answers
    ADD CONSTRAINT uq_answer_user_question UNIQUE (user_id, question_number);


--
-- Name: cart_items uq_cart_item; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.cart_items
    ADD CONSTRAINT uq_cart_item UNIQUE (cart_id, menu_item_id);


--
-- Name: security_flags uq_flag_pattern_target_day; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.security_flags
    ADD CONSTRAINT uq_flag_pattern_target_day UNIQUE (pattern, target, flag_date);


--
-- Name: users users_email_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.users
    ADD CONSTRAINT users_email_key UNIQUE (email);


--
-- Name: users users_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.users
    ADD CONSTRAINT users_pkey PRIMARY KEY (id);


--
-- Name: ix_activity_log_created_at; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_activity_log_created_at ON public.activity_log USING btree (created_at);


--
-- Name: ix_activity_log_event_type; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_activity_log_event_type ON public.activity_log USING btree (event_type);


--
-- Name: ix_activity_log_ip_address; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_activity_log_ip_address ON public.activity_log USING btree (ip_address);


--
-- Name: ix_activity_log_ip_created; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_activity_log_ip_created ON public.activity_log USING btree (ip_address, created_at);


--
-- Name: ix_activity_log_type_created; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_activity_log_type_created ON public.activity_log USING btree (event_type, created_at);


--
-- Name: ix_activity_log_user_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_activity_log_user_id ON public.activity_log USING btree (user_id);


--
-- Name: ix_activity_log_username_typed; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_activity_log_username_typed ON public.activity_log USING btree (username_typed);


--
-- Name: ix_addresses_user_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_addresses_user_id ON public.addresses USING btree (user_id);


--
-- Name: ix_audit_logs_action; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_audit_logs_action ON public.audit_logs USING btree (action);


--
-- Name: ix_audit_logs_created_at; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_audit_logs_created_at ON public.audit_logs USING btree (created_at);


--
-- Name: ix_cart_items_cart_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_cart_items_cart_id ON public.cart_items USING btree (cart_id);


--
-- Name: ix_deliveries_rider_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_deliveries_rider_id ON public.deliveries USING btree (rider_id);


--
-- Name: ix_ip_blocks_blocked_until; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_ip_blocks_blocked_until ON public.ip_blocks USING btree (blocked_until);


--
-- Name: ix_login_attempts_username; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_login_attempts_username ON public.login_attempts USING btree (username);


--
-- Name: ix_menu_items_restaurant_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_menu_items_restaurant_id ON public.menu_items USING btree (restaurant_id);


--
-- Name: ix_notifications_created_at; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_notifications_created_at ON public.notifications USING btree (created_at);


--
-- Name: ix_notifications_user_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_notifications_user_id ON public.notifications USING btree (user_id);


--
-- Name: ix_notifications_user_unread; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_notifications_user_unread ON public.notifications USING btree (user_id, is_read);


--
-- Name: ix_order_items_order_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_order_items_order_id ON public.order_items USING btree (order_id);


--
-- Name: ix_order_status_history_order_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_order_status_history_order_id ON public.order_status_history USING btree (order_id);


--
-- Name: ix_orders_placed_at; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_orders_placed_at ON public.orders USING btree (placed_at);


--
-- Name: ix_orders_restaurant_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_orders_restaurant_id ON public.orders USING btree (restaurant_id);


--
-- Name: ix_orders_status; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_orders_status ON public.orders USING btree (status);


--
-- Name: ix_orders_user_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_orders_user_id ON public.orders USING btree (user_id);


--
-- Name: ix_otp_codes_created_at; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_otp_codes_created_at ON public.otp_codes USING btree (created_at);


--
-- Name: ix_otp_codes_expires_at; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_otp_codes_expires_at ON public.otp_codes USING btree (expires_at);


--
-- Name: ix_otp_codes_purpose; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_otp_codes_purpose ON public.otp_codes USING btree (purpose);


--
-- Name: ix_otp_codes_purpose_target; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_otp_codes_purpose_target ON public.otp_codes USING btree (purpose, target);


--
-- Name: ix_otp_codes_target; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_otp_codes_target ON public.otp_codes USING btree (target);


--
-- Name: ix_otp_codes_user_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_otp_codes_user_id ON public.otp_codes USING btree (user_id);


--
-- Name: ix_password_history_created_at; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_password_history_created_at ON public.password_history USING btree (created_at);


--
-- Name: ix_password_history_user_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_password_history_user_id ON public.password_history USING btree (user_id);


--
-- Name: ix_restaurants_category_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_restaurants_category_id ON public.restaurants USING btree (category_id);


--
-- Name: ix_reviews_restaurant_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_reviews_restaurant_id ON public.reviews USING btree (restaurant_id);


--
-- Name: ix_reviews_user_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_reviews_user_id ON public.reviews USING btree (user_id);


--
-- Name: ix_security_answers_user_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_security_answers_user_id ON public.security_answers USING btree (user_id);


--
-- Name: ix_security_flags_flag_date; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_security_flags_flag_date ON public.security_flags USING btree (flag_date);


--
-- Name: ix_security_flags_pattern; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_security_flags_pattern ON public.security_flags USING btree (pattern);


--
-- Name: ix_security_flags_target; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_security_flags_target ON public.security_flags USING btree (target);


--
-- Name: ix_users_id_number; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX ix_users_id_number ON public.users USING btree (id_number);


--
-- Name: ix_users_phone_index; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_users_phone_index ON public.users USING btree (phone_index);


--
-- Name: ix_users_role_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ix_users_role_id ON public.users USING btree (role_id);


--
-- Name: ix_users_username; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX ix_users_username ON public.users USING btree (username);


--
-- Name: uq_orders_user_idempotency; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX uq_orders_user_idempotency ON public.orders USING btree (user_id, idempotency_key);


--
-- Name: activity_log activity_log_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.activity_log
    ADD CONSTRAINT activity_log_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.users(id);


--
-- Name: addresses addresses_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.addresses
    ADD CONSTRAINT addresses_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.users(id);


--
-- Name: audit_logs audit_logs_actor_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.audit_logs
    ADD CONSTRAINT audit_logs_actor_user_id_fkey FOREIGN KEY (actor_user_id) REFERENCES public.users(id);


--
-- Name: cart_items cart_items_cart_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.cart_items
    ADD CONSTRAINT cart_items_cart_id_fkey FOREIGN KEY (cart_id) REFERENCES public.carts(id);


--
-- Name: cart_items cart_items_menu_item_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.cart_items
    ADD CONSTRAINT cart_items_menu_item_id_fkey FOREIGN KEY (menu_item_id) REFERENCES public.menu_items(id);


--
-- Name: carts carts_restaurant_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.carts
    ADD CONSTRAINT carts_restaurant_id_fkey FOREIGN KEY (restaurant_id) REFERENCES public.restaurants(id);


--
-- Name: carts carts_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.carts
    ADD CONSTRAINT carts_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.users(id);


--
-- Name: deliveries deliveries_order_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.deliveries
    ADD CONSTRAINT deliveries_order_id_fkey FOREIGN KEY (order_id) REFERENCES public.orders(id);


--
-- Name: deliveries deliveries_rider_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.deliveries
    ADD CONSTRAINT deliveries_rider_id_fkey FOREIGN KEY (rider_id) REFERENCES public.riders(id);


--
-- Name: delivery_modes delivery_modes_restaurant_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.delivery_modes
    ADD CONSTRAINT delivery_modes_restaurant_id_fkey FOREIGN KEY (restaurant_id) REFERENCES public.restaurants(id);


--
-- Name: favorites favorites_restaurant_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.favorites
    ADD CONSTRAINT favorites_restaurant_id_fkey FOREIGN KEY (restaurant_id) REFERENCES public.restaurants(id);


--
-- Name: favorites favorites_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.favorites
    ADD CONSTRAINT favorites_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.users(id);


--
-- Name: menu_items menu_items_restaurant_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.menu_items
    ADD CONSTRAINT menu_items_restaurant_id_fkey FOREIGN KEY (restaurant_id) REFERENCES public.restaurants(id);


--
-- Name: notifications notifications_order_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.notifications
    ADD CONSTRAINT notifications_order_id_fkey FOREIGN KEY (order_id) REFERENCES public.orders(id);


--
-- Name: notifications notifications_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.notifications
    ADD CONSTRAINT notifications_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.users(id);


--
-- Name: order_items order_items_menu_item_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.order_items
    ADD CONSTRAINT order_items_menu_item_id_fkey FOREIGN KEY (menu_item_id) REFERENCES public.menu_items(id);


--
-- Name: order_items order_items_order_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.order_items
    ADD CONSTRAINT order_items_order_id_fkey FOREIGN KEY (order_id) REFERENCES public.orders(id);


--
-- Name: order_status_history order_status_history_order_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.order_status_history
    ADD CONSTRAINT order_status_history_order_id_fkey FOREIGN KEY (order_id) REFERENCES public.orders(id);


--
-- Name: orders orders_address_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.orders
    ADD CONSTRAINT orders_address_id_fkey FOREIGN KEY (address_id) REFERENCES public.addresses(id);


--
-- Name: orders orders_restaurant_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.orders
    ADD CONSTRAINT orders_restaurant_id_fkey FOREIGN KEY (restaurant_id) REFERENCES public.restaurants(id);


--
-- Name: orders orders_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.orders
    ADD CONSTRAINT orders_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.users(id);


--
-- Name: otp_codes otp_codes_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.otp_codes
    ADD CONSTRAINT otp_codes_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.users(id);


--
-- Name: password_history password_history_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.password_history
    ADD CONSTRAINT password_history_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.users(id);


--
-- Name: payments payments_order_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.payments
    ADD CONSTRAINT payments_order_id_fkey FOREIGN KEY (order_id) REFERENCES public.orders(id);


--
-- Name: restaurants restaurants_category_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.restaurants
    ADD CONSTRAINT restaurants_category_id_fkey FOREIGN KEY (category_id) REFERENCES public.categories(id);


--
-- Name: restaurants restaurants_owner_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.restaurants
    ADD CONSTRAINT restaurants_owner_user_id_fkey FOREIGN KEY (owner_user_id) REFERENCES public.users(id);


--
-- Name: reviews reviews_order_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.reviews
    ADD CONSTRAINT reviews_order_id_fkey FOREIGN KEY (order_id) REFERENCES public.orders(id);


--
-- Name: reviews reviews_restaurant_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.reviews
    ADD CONSTRAINT reviews_restaurant_id_fkey FOREIGN KEY (restaurant_id) REFERENCES public.restaurants(id);


--
-- Name: reviews reviews_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.reviews
    ADD CONSTRAINT reviews_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.users(id);


--
-- Name: riders riders_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.riders
    ADD CONSTRAINT riders_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.users(id);


--
-- Name: security_answers security_answers_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.security_answers
    ADD CONSTRAINT security_answers_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.users(id);


--
-- Name: users users_role_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.users
    ADD CONSTRAINT users_role_id_fkey FOREIGN KEY (role_id) REFERENCES public.roles(id);


--
-- PostgreSQL database dump complete
--

\unrestrict 6zIQps0mPNbmPMO8KSRNqxdo8DXxdWKVpxXhRvfmP3OG55TzqsvdWeiq0tDPuRN

