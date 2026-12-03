--
-- PostgreSQL database dump
--

\restrict d0O10mb0TR8uHssMXUwHMRKXZAmXUV2k3qFiOY0NerxlTk84x6oAsptU0j1hJuQ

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

SET default_tablespace = '';

SET default_table_access_method = heap;

--
-- Name: addresses; Type: TABLE; Schema: public; Owner: postgres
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
    created_at timestamp without time zone NOT NULL
);


ALTER TABLE public.addresses OWNER TO postgres;

--
-- Name: addresses_id_seq; Type: SEQUENCE; Schema: public; Owner: postgres
--

CREATE SEQUENCE public.addresses_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.addresses_id_seq OWNER TO postgres;

--
-- Name: addresses_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: postgres
--

ALTER SEQUENCE public.addresses_id_seq OWNED BY public.addresses.id;


--
-- Name: alembic_version; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.alembic_version (
    version_num character varying(32) NOT NULL
);


ALTER TABLE public.alembic_version OWNER TO postgres;

--
-- Name: app_settings; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.app_settings (
    key character varying(60) NOT NULL,
    value character varying(255) NOT NULL
);


ALTER TABLE public.app_settings OWNER TO postgres;

--
-- Name: barangays; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.barangays (
    id integer NOT NULL,
    name character varying(120) NOT NULL,
    delivery_fee numeric(6,2),
    is_deliverable boolean NOT NULL
);


ALTER TABLE public.barangays OWNER TO postgres;

--
-- Name: barangays_id_seq; Type: SEQUENCE; Schema: public; Owner: postgres
--

CREATE SEQUENCE public.barangays_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.barangays_id_seq OWNER TO postgres;

--
-- Name: barangays_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: postgres
--

ALTER SEQUENCE public.barangays_id_seq OWNED BY public.barangays.id;


--
-- Name: cart_items; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.cart_items (
    id integer NOT NULL,
    cart_id integer NOT NULL,
    menu_item_id integer NOT NULL,
    quantity smallint NOT NULL,
    CONSTRAINT ck_cart_qty CHECK (((quantity > 0) AND (quantity < 100)))
);


ALTER TABLE public.cart_items OWNER TO postgres;

--
-- Name: cart_items_id_seq; Type: SEQUENCE; Schema: public; Owner: postgres
--

CREATE SEQUENCE public.cart_items_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.cart_items_id_seq OWNER TO postgres;

--
-- Name: cart_items_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: postgres
--

ALTER SEQUENCE public.cart_items_id_seq OWNED BY public.cart_items.id;


--
-- Name: carts; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.carts (
    id integer NOT NULL,
    user_id integer NOT NULL,
    restaurant_id integer,
    promo_code character varying(40),
    updated_at timestamp without time zone
);


ALTER TABLE public.carts OWNER TO postgres;

--
-- Name: carts_id_seq; Type: SEQUENCE; Schema: public; Owner: postgres
--

CREATE SEQUENCE public.carts_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.carts_id_seq OWNER TO postgres;

--
-- Name: carts_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: postgres
--

ALTER SEQUENCE public.carts_id_seq OWNED BY public.carts.id;


--
-- Name: categories; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.categories (
    id integer NOT NULL,
    name character varying(40) NOT NULL,
    icon character varying(8),
    is_active boolean NOT NULL,
    sort_order integer NOT NULL
);


ALTER TABLE public.categories OWNER TO postgres;

--
-- Name: categories_id_seq; Type: SEQUENCE; Schema: public; Owner: postgres
--

CREATE SEQUENCE public.categories_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.categories_id_seq OWNER TO postgres;

--
-- Name: categories_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: postgres
--

ALTER SEQUENCE public.categories_id_seq OWNED BY public.categories.id;


--
-- Name: deliveries; Type: TABLE; Schema: public; Owner: postgres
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


ALTER TABLE public.deliveries OWNER TO postgres;

--
-- Name: deliveries_id_seq; Type: SEQUENCE; Schema: public; Owner: postgres
--

CREATE SEQUENCE public.deliveries_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.deliveries_id_seq OWNER TO postgres;

--
-- Name: deliveries_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: postgres
--

ALTER SEQUENCE public.deliveries_id_seq OWNED BY public.deliveries.id;


--
-- Name: delivery_modes; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.delivery_modes (
    restaurant_id integer NOT NULL,
    mode character varying(20) NOT NULL
);


ALTER TABLE public.delivery_modes OWNER TO postgres;

--
-- Name: favorites; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.favorites (
    user_id integer NOT NULL,
    restaurant_id integer NOT NULL,
    created_at timestamp without time zone NOT NULL
);


ALTER TABLE public.favorites OWNER TO postgres;

--
-- Name: menu_items; Type: TABLE; Schema: public; Owner: postgres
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


ALTER TABLE public.menu_items OWNER TO postgres;

--
-- Name: menu_items_id_seq; Type: SEQUENCE; Schema: public; Owner: postgres
--

CREATE SEQUENCE public.menu_items_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.menu_items_id_seq OWNER TO postgres;

--
-- Name: menu_items_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: postgres
--

ALTER SEQUENCE public.menu_items_id_seq OWNED BY public.menu_items.id;


--
-- Name: order_items; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.order_items (
    id integer NOT NULL,
    order_id integer NOT NULL,
    menu_item_id integer NOT NULL,
    quantity smallint NOT NULL,
    unit_price numeric(6,2) NOT NULL,
    CONSTRAINT ck_order_qty CHECK ((quantity > 0))
);


ALTER TABLE public.order_items OWNER TO postgres;

--
-- Name: order_items_id_seq; Type: SEQUENCE; Schema: public; Owner: postgres
--

CREATE SEQUENCE public.order_items_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.order_items_id_seq OWNER TO postgres;

--
-- Name: order_items_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: postgres
--

ALTER SEQUENCE public.order_items_id_seq OWNED BY public.order_items.id;


--
-- Name: order_status_history; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.order_status_history (
    id integer NOT NULL,
    order_id integer NOT NULL,
    status character varying(40) NOT NULL,
    note character varying(200),
    created_at timestamp without time zone NOT NULL
);


ALTER TABLE public.order_status_history OWNER TO postgres;

--
-- Name: order_status_history_id_seq; Type: SEQUENCE; Schema: public; Owner: postgres
--

CREATE SEQUENCE public.order_status_history_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.order_status_history_id_seq OWNER TO postgres;

--
-- Name: order_status_history_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: postgres
--

ALTER SEQUENCE public.order_status_history_id_seq OWNED BY public.order_status_history.id;


--
-- Name: orders; Type: TABLE; Schema: public; Owner: postgres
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
    delivered_at timestamp without time zone
);


ALTER TABLE public.orders OWNER TO postgres;

--
-- Name: orders_id_seq; Type: SEQUENCE; Schema: public; Owner: postgres
--

CREATE SEQUENCE public.orders_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.orders_id_seq OWNER TO postgres;

--
-- Name: orders_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: postgres
--

ALTER SEQUENCE public.orders_id_seq OWNED BY public.orders.id;


--
-- Name: payments; Type: TABLE; Schema: public; Owner: postgres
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


ALTER TABLE public.payments OWNER TO postgres;

--
-- Name: payments_id_seq; Type: SEQUENCE; Schema: public; Owner: postgres
--

CREATE SEQUENCE public.payments_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.payments_id_seq OWNER TO postgres;

--
-- Name: payments_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: postgres
--

ALTER SEQUENCE public.payments_id_seq OWNED BY public.payments.id;


--
-- Name: promo_codes; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.promo_codes (
    code character varying(40) NOT NULL,
    discount_type character varying(10) NOT NULL,
    discount_value numeric(8,2) NOT NULL,
    min_order numeric(8,2) NOT NULL,
    is_active boolean NOT NULL,
    description character varying(200),
    CONSTRAINT ck_promo_type CHECK (((discount_type)::text = ANY ((ARRAY['percent'::character varying, 'fixed'::character varying])::text[]))),
    CONSTRAINT ck_promo_value CHECK ((discount_value >= (0)::numeric))
);


ALTER TABLE public.promo_codes OWNER TO postgres;

--
-- Name: restaurants; Type: TABLE; Schema: public; Owner: postgres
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
    created_at timestamp without time zone NOT NULL
);


ALTER TABLE public.restaurants OWNER TO postgres;

--
-- Name: restaurants_id_seq; Type: SEQUENCE; Schema: public; Owner: postgres
--

CREATE SEQUENCE public.restaurants_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.restaurants_id_seq OWNER TO postgres;

--
-- Name: restaurants_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: postgres
--

ALTER SEQUENCE public.restaurants_id_seq OWNED BY public.restaurants.id;


--
-- Name: reviews; Type: TABLE; Schema: public; Owner: postgres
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


ALTER TABLE public.reviews OWNER TO postgres;

--
-- Name: reviews_id_seq; Type: SEQUENCE; Schema: public; Owner: postgres
--

CREATE SEQUENCE public.reviews_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.reviews_id_seq OWNER TO postgres;

--
-- Name: reviews_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: postgres
--

ALTER SEQUENCE public.reviews_id_seq OWNED BY public.reviews.id;


--
-- Name: riders; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.riders (
    id integer NOT NULL,
    user_id integer NOT NULL,
    vehicle character varying(60),
    plate_number character varying(20),
    license_no character varying(40),
    is_available boolean NOT NULL,
    created_at timestamp without time zone NOT NULL
);


ALTER TABLE public.riders OWNER TO postgres;

--
-- Name: riders_id_seq; Type: SEQUENCE; Schema: public; Owner: postgres
--

CREATE SEQUENCE public.riders_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.riders_id_seq OWNER TO postgres;

--
-- Name: riders_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: postgres
--

ALTER SEQUENCE public.riders_id_seq OWNED BY public.riders.id;


--
-- Name: roles; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.roles (
    id integer NOT NULL,
    name character varying(20) NOT NULL
);


ALTER TABLE public.roles OWNER TO postgres;

--
-- Name: roles_id_seq; Type: SEQUENCE; Schema: public; Owner: postgres
--

CREATE SEQUENCE public.roles_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.roles_id_seq OWNER TO postgres;

--
-- Name: roles_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: postgres
--

ALTER SEQUENCE public.roles_id_seq OWNED BY public.roles.id;


--
-- Name: users; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.users (
    id integer NOT NULL,
    full_name character varying(120) NOT NULL,
    email character varying(255) NOT NULL,
    phone character varying(20),
    password_hash character varying(255) NOT NULL,
    role_id integer NOT NULL,
    is_active boolean NOT NULL,
    created_at timestamp without time zone NOT NULL
);


ALTER TABLE public.users OWNER TO postgres;

--
-- Name: users_id_seq; Type: SEQUENCE; Schema: public; Owner: postgres
--

CREATE SEQUENCE public.users_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.users_id_seq OWNER TO postgres;

--
-- Name: users_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: postgres
--

ALTER SEQUENCE public.users_id_seq OWNED BY public.users.id;


--
-- Name: addresses id; Type: DEFAULT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.addresses ALTER COLUMN id SET DEFAULT nextval('public.addresses_id_seq'::regclass);


--
-- Name: barangays id; Type: DEFAULT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.barangays ALTER COLUMN id SET DEFAULT nextval('public.barangays_id_seq'::regclass);


--
-- Name: cart_items id; Type: DEFAULT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.cart_items ALTER COLUMN id SET DEFAULT nextval('public.cart_items_id_seq'::regclass);


--
-- Name: carts id; Type: DEFAULT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.carts ALTER COLUMN id SET DEFAULT nextval('public.carts_id_seq'::regclass);


--
-- Name: categories id; Type: DEFAULT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.categories ALTER COLUMN id SET DEFAULT nextval('public.categories_id_seq'::regclass);


--
-- Name: deliveries id; Type: DEFAULT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.deliveries ALTER COLUMN id SET DEFAULT nextval('public.deliveries_id_seq'::regclass);


--
-- Name: menu_items id; Type: DEFAULT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.menu_items ALTER COLUMN id SET DEFAULT nextval('public.menu_items_id_seq'::regclass);


--
-- Name: order_items id; Type: DEFAULT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.order_items ALTER COLUMN id SET DEFAULT nextval('public.order_items_id_seq'::regclass);


--
-- Name: order_status_history id; Type: DEFAULT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.order_status_history ALTER COLUMN id SET DEFAULT nextval('public.order_status_history_id_seq'::regclass);


--
-- Name: orders id; Type: DEFAULT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.orders ALTER COLUMN id SET DEFAULT nextval('public.orders_id_seq'::regclass);


--
-- Name: payments id; Type: DEFAULT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.payments ALTER COLUMN id SET DEFAULT nextval('public.payments_id_seq'::regclass);


--
-- Name: restaurants id; Type: DEFAULT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.restaurants ALTER COLUMN id SET DEFAULT nextval('public.restaurants_id_seq'::regclass);


--
-- Name: reviews id; Type: DEFAULT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.reviews ALTER COLUMN id SET DEFAULT nextval('public.reviews_id_seq'::regclass);


--
-- Name: riders id; Type: DEFAULT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.riders ALTER COLUMN id SET DEFAULT nextval('public.riders_id_seq'::regclass);


--
-- Name: roles id; Type: DEFAULT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.roles ALTER COLUMN id SET DEFAULT nextval('public.roles_id_seq'::regclass);


--
-- Name: users id; Type: DEFAULT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.users ALTER COLUMN id SET DEFAULT nextval('public.users_id_seq'::regclass);


--
-- Data for Name: addresses; Type: TABLE DATA; Schema: public; Owner: postgres
--

COPY public.addresses (id, user_id, label, street, apt, barangay, city, is_default, created_at) FROM stdin;
2	5	Home	M.R. Palma St., Cabadbaran	\N	Poblacion 2	Cabadbaran City	t	2026-10-25 07:42:18.795395
1	1	Home	M.R. Palma Street	Purok 2	Poblacion 2	Cabadbaran City	t	2026-10-25 07:42:11.08913
\.


--
-- Data for Name: alembic_version; Type: TABLE DATA; Schema: public; Owner: postgres
--

COPY public.alembic_version (version_num) FROM stdin;
5161293a74e8
\.


--
-- Data for Name: app_settings; Type: TABLE DATA; Schema: public; Owner: postgres
--

COPY public.app_settings (key, value) FROM stdin;
delivery_mode	flat
service_fee	45.00
\.


--
-- Data for Name: barangays; Type: TABLE DATA; Schema: public; Owner: postgres
--

COPY public.barangays (id, name, delivery_fee, is_deliverable) FROM stdin;
1	Bay-ang	29.00	t
2	Bayugan 1	29.00	t
3	Bayugan 2	29.00	t
4	Bayugan 3	29.00	t
5	Bita-og	29.00	t
6	Bradford	29.00	t
7	Bukid	\N	f
8	Cabudlan	29.00	t
9	Cawayan	29.00	t
10	Comagascas 1	29.00	t
11	Comagascas 2	29.00	t
12	Comagascas 3	29.00	t
13	Calamba	29.00	t
14	Calib-asan	29.00	t
15	Cubay	29.00	t
16	Dayupayan	29.00	t
17	Katugasan	29.00	t
18	Kauswagan	29.00	t
19	Kubom	29.00	t
20	Lumbocan	29.00	t
21	Maharlika	29.00	t
22	Palma Superior	29.00	t
23	Puting Bato	\N	f
24	Poblacion 1	29.00	t
25	Poblacion 2	29.00	t
26	Poblacion 3	29.00	t
27	San Isidro	29.00	t
28	San Jose	29.00	t
29	Sanghan	29.00	t
30	Better Living	29.00	t
31	Mabini	29.00	t
32	Leon Dagohoy	29.00	t
\.


--
-- Data for Name: cart_items; Type: TABLE DATA; Schema: public; Owner: postgres
--

COPY public.cart_items (id, cart_id, menu_item_id, quantity) FROM stdin;
\.


--
-- Data for Name: carts; Type: TABLE DATA; Schema: public; Owner: postgres
--

COPY public.carts (id, user_id, restaurant_id, promo_code, updated_at) FROM stdin;
1	5	\N	\N	2026-10-25 15:11:45.255129
2	1	\N	\N	2026-10-25 16:23:25.94384
\.


--
-- Data for Name: categories; Type: TABLE DATA; Schema: public; Owner: postgres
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
-- Data for Name: deliveries; Type: TABLE DATA; Schema: public; Owner: postgres
--

COPY public.deliveries (id, order_id, rider_id, status, picked_up_at, delivered_at, created_at) FROM stdin;
1	1	1	delivered	2026-10-25 07:42:19.592254	2026-10-25 07:42:19.608087	2026-10-25 07:42:19.557921
2	2	1	delivered	2026-10-25 07:50:42.379749	2026-10-25 07:50:42.404747	2026-10-25 07:50:42.336974
3	3	1	delivered	2026-10-25 07:50:47.997119	2026-10-25 07:50:48.022388	2026-10-25 07:50:47.948194
4	4	1	delivered	2026-10-25 08:29:56.372937	2026-10-25 08:29:56.385949	2026-10-25 08:29:56.349987
5	5	1	delivered	2026-10-25 15:08:47.738766	2026-10-25 15:08:47.757135	2026-10-25 15:08:47.701254
6	6	1	delivered	2026-10-25 15:11:45.913302	2026-10-25 15:11:45.929845	2026-10-25 15:11:45.878955
\.


--
-- Data for Name: delivery_modes; Type: TABLE DATA; Schema: public; Owner: postgres
--

COPY public.delivery_modes (restaurant_id, mode) FROM stdin;
\.


--
-- Data for Name: favorites; Type: TABLE DATA; Schema: public; Owner: postgres
--

COPY public.favorites (user_id, restaurant_id, created_at) FROM stdin;
\.


--
-- Data for Name: menu_items; Type: TABLE DATA; Schema: public; Owner: postgres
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
-- Data for Name: order_items; Type: TABLE DATA; Schema: public; Owner: postgres
--

COPY public.order_items (id, order_id, menu_item_id, quantity, unit_price) FROM stdin;
1	1	1	3	245.00
2	2	1	3	245.00
3	3	1	3	245.00
4	4	1	3	245.00
5	5	1	3	245.00
6	6	1	3	245.00
7	7	1	2	245.00
8	7	3	1	65.00
9	8	7	1	225.00
\.


--
-- Data for Name: order_status_history; Type: TABLE DATA; Schema: public; Owner: postgres
--

COPY public.order_status_history (id, order_id, status, note, created_at) FROM stdin;
1	1	pending	Order placed. Waiting for the kitchen to accept.	2026-10-25 07:42:18.942435
2	1	accepted	Order confirmed by the restaurant.	2026-10-25 07:42:19.234323
3	1	preparing	Your food is being prepared.	2026-10-25 07:42:19.255042
4	1	ready_for_pickup	Ready! Waiting for a rider to pick it up.	2026-10-25 07:42:19.267836
5	1	out_for_delivery	Your rider is on the way with your order.	2026-10-25 07:42:19.594557
6	1	delivered	Delivered. Enjoy your meal!	2026-10-25 07:42:19.612865
7	2	pending	Order placed. Waiting for the kitchen to accept.	2026-10-25 07:50:41.254967
8	2	accepted	Order confirmed by the restaurant.	2026-10-25 07:50:41.783207
9	2	preparing	Your food is being prepared.	2026-10-25 07:50:41.813017
10	2	ready_for_pickup	Ready! Waiting for a rider to pick it up.	2026-10-25 07:50:41.835203
11	2	out_for_delivery	Your rider is on the way with your order.	2026-10-25 07:50:42.383567
12	2	delivered	Delivered. Enjoy your meal!	2026-10-25 07:50:42.412133
13	3	pending	Order placed. Waiting for the kitchen to accept.	2026-10-25 07:50:46.886137
14	3	accepted	Order confirmed by the restaurant.	2026-10-25 07:50:47.411056
15	3	preparing	Your food is being prepared.	2026-10-25 07:50:47.432926
16	3	ready_for_pickup	Ready! Waiting for a rider to pick it up.	2026-10-25 07:50:47.455366
17	3	out_for_delivery	Your rider is on the way with your order.	2026-10-25 07:50:48.001058
18	3	delivered	Delivered. Enjoy your meal!	2026-10-25 07:50:48.030585
19	4	pending	Order placed. Waiting for the kitchen to accept.	2026-10-25 08:29:55.831648
20	4	accepted	Order confirmed by the restaurant.	2026-10-25 08:29:56.091354
21	4	preparing	Your food is being prepared.	2026-10-25 08:29:56.102061
22	4	ready_for_pickup	Ready! Waiting for a rider to pick it up.	2026-10-25 08:29:56.112302
23	4	out_for_delivery	Your rider is on the way with your order.	2026-10-25 08:29:56.375213
24	4	delivered	Delivered. Enjoy your meal!	2026-10-25 08:29:56.389619
25	5	pending	Order placed. Waiting for the kitchen to accept.	2026-10-25 15:08:47.054858
26	5	accepted	Order confirmed by the restaurant.	2026-10-25 15:08:47.370761
27	5	preparing	Your food is being prepared.	2026-10-25 15:08:47.387841
28	5	ready_for_pickup	Ready! Waiting for a rider to pick it up.	2026-10-25 15:08:47.403292
29	5	out_for_delivery	Your rider is on the way with your order.	2026-10-25 15:08:47.741677
30	5	delivered	Delivered. Enjoy your meal!	2026-10-25 15:08:47.762971
31	6	pending	Order placed. Waiting for the kitchen to accept.	2026-10-25 15:11:45.246785
32	6	accepted	Order confirmed by the restaurant.	2026-10-25 15:11:45.553725
33	6	preparing	Your food is being prepared.	2026-10-25 15:11:45.578239
34	6	ready_for_pickup	Ready! Waiting for a rider to pick it up.	2026-10-25 15:11:45.593412
35	6	out_for_delivery	Your rider is on the way with your order.	2026-10-25 15:11:45.915646
36	6	delivered	Delivered. Enjoy your meal!	2026-10-25 15:11:45.93549
37	7	pending	Order placed. Waiting for the kitchen to accept.	2026-10-25 16:11:17.684303
38	8	pending	Order placed. Waiting for the kitchen to accept.	2026-10-25 16:23:25.935482
\.


--
-- Data for Name: orders; Type: TABLE DATA; Schema: public; Owner: postgres
--

COPY public.orders (id, user_id, restaurant_id, address_id, status, subtotal, delivery_fee, service_fee, discount, total, promo_code, payment_method, customer_note, placed_at, delivered_at) FROM stdin;
1	5	1	2	delivered	735.00	0.00	45.00	183.75	596.25	LUNCHLOVE	cod	Extra napkins please	2026-10-25 07:42:18.929119	2026-10-25 07:42:19.610422
2	5	1	2	delivered	735.00	0.00	45.00	183.75	596.25	LUNCHLOVE	cod	Extra napkins please	2026-10-25 07:50:41.232919	2026-10-25 07:50:42.408368
3	5	1	2	delivered	735.00	0.00	45.00	183.75	596.25	LUNCHLOVE	cod	Extra napkins please	2026-10-25 07:50:46.866753	2026-10-25 07:50:48.026597
4	5	1	2	delivered	735.00	0.00	45.00	183.75	596.25	LUNCHLOVE	cod	Extra napkins please	2026-10-25 08:29:55.821146	2026-10-25 08:29:56.387924
5	5	1	2	delivered	735.00	0.00	45.00	183.75	596.25	LUNCHLOVE	cod	Extra napkins please	2026-10-25 15:08:47.041175	2026-10-25 15:08:47.759901
6	5	1	2	delivered	735.00	0.00	45.00	183.75	596.25	LUNCHLOVE	cod	Extra napkins please	2026-10-25 15:11:45.234745	2026-10-25 15:11:45.932724
7	1	1	1	pending	555.00	0.00	45.00	0.00	600.00	\N	cod	\N	2026-10-25 16:11:17.659646	\N
8	1	3	1	pending	225.00	0.00	45.00	0.00	270.00	\N	cod	\N	2026-10-25 16:23:25.918772	\N
\.


--
-- Data for Name: payments; Type: TABLE DATA; Schema: public; Owner: postgres
--

COPY public.payments (id, order_id, method, status, amount, reference_no, created_at) FROM stdin;
1	1	cod	paid	596.25	\N	2026-10-25 07:42:18.947537
2	2	cod	paid	596.25	\N	2026-10-25 07:50:41.260376
3	3	cod	paid	596.25	\N	2026-10-25 07:50:46.892408
4	4	cod	paid	596.25	\N	2026-10-25 08:29:55.834073
5	5	cod	paid	596.25	\N	2026-10-25 15:08:47.058828
6	6	cod	paid	596.25	\N	2026-10-25 15:11:45.250168
7	7	cod	pending	600.00	\N	2026-10-25 16:11:17.689433
8	8	cod	pending	270.00	\N	2026-10-25 16:23:25.938636
\.


--
-- Data for Name: promo_codes; Type: TABLE DATA; Schema: public; Owner: postgres
--

COPY public.promo_codes (code, discount_type, discount_value, min_order, is_active, description) FROM stdin;
LUNCHLOVE	percent	25.00	500.00	t	Save 25% on lunch orders of ₱500+
HELLOCABA	fixed	100.00	500.00	t	₱100 off your first order of ₱500+
\.


--
-- Data for Name: restaurants; Type: TABLE DATA; Schema: public; Owner: postgres
--

COPY public.restaurants (id, owner_user_id, name, category_id, cuisine, tags, description, image_url, badge, rating, rating_count, price_range, delivery_fee, delivery_time_min, delivery_time_max, is_featured, is_active, is_open, created_at) FROM stdin;
2	\N	Bun & Beyond	2	burgers	American · Burgers · Comfort food	Smashed patties and crinkle fries, stacked high.	https://images.unsplash.com/photo-1568901346375-23c9450c58cd?auto=format&fit=crop&w=800&q=60	20% OFF YOUR FIRST ORDER	4.80	168	₱75–200	49.00	15	25	t	t	t	2026-10-25 07:42:10.780053
3	\N	Plazza Kitchen	3	pizza	Italian · Wood-fired Pizza · Pasta	Neapolitan pies straight from a wood-fired oven.	https://images.unsplash.com/photo-1574071318508-1cdbab80d002?auto=format&fit=crop&w=800&q=60	A NEIGHBORHOOD CLASSIC	4.90	312	₱200–450	0.00	25	35	t	t	t	2026-10-25 07:42:10.782108
4	\N	Kaon sa Cabadbaran	5	asian	Filipino · BBQ · Silog Plates	Homegrown Caraga flavors: pork BBQ, silog plates, and halo-halo.	https://images.unsplash.com/photo-1504674900247-0877df9cc836?auto=format&fit=crop&w=800&q=60	MOST ORDERED ON CUSAYS	4.70	95	₱60–180	35.00	20	35	f	t	t	2026-10-25 07:42:10.784081
5	\N	Cabadbaran Sweet Spot	6	desserts	Desserts · Milk tea · Cakes	Sweet liveable desserts: leche flan cakes, milk tea, and kakanin.	https://images.unsplash.com/photo-1488477181946-6428a0291777?auto=format&fit=crop&w=800&q=60	SWEET DEALS	4.80	120	₱50–160	29.00	15	30	f	t	t	2026-10-25 07:42:10.786828
1	2	The Good Bowl	4	healthy	Healthy · Bowls · Feel-good food	Feel-good bowls made with market-fresh ingredients.	https://images.unsplash.com/photo-1512058564366-18510be2db19?auto=format&fit=crop&w=800&q=60	LOCAL FAVORITE	5.00	6	₱65–250	0.00	20	30	t	t	t	2026-10-25 07:42:10.775733
\.


--
-- Data for Name: reviews; Type: TABLE DATA; Schema: public; Owner: postgres
--

COPY public.reviews (id, order_id, user_id, restaurant_id, rating, comment, created_at) FROM stdin;
1	1	5	1	5	Ang sarap!	2026-10-25 07:42:19.651514
2	2	5	1	5	Ang sarap!	2026-10-25 07:50:42.473957
3	3	5	1	5	Ang sarap!	2026-10-25 07:50:48.092146
4	4	5	1	5	Ang sarap!	2026-10-25 08:29:56.425226
5	5	5	1	5	Ang sarap!	2026-10-25 15:08:47.811606
6	6	5	1	5	Ang sarap!	2026-10-25 15:11:45.983956
\.


--
-- Data for Name: riders; Type: TABLE DATA; Schema: public; Owner: postgres
--

COPY public.riders (id, user_id, vehicle, plate_number, license_no, is_available, created_at) FROM stdin;
1	3	Motorcycle	AGN-4321	\N	t	2026-10-25 07:42:11.609195
\.


--
-- Data for Name: roles; Type: TABLE DATA; Schema: public; Owner: postgres
--

COPY public.roles (id, name) FROM stdin;
1	customer
2	restaurant
3	rider
4	admin
\.


--
-- Data for Name: users; Type: TABLE DATA; Schema: public; Owner: postgres
--

COPY public.users (id, full_name, email, phone, password_hash, role_id, is_active, created_at) FROM stdin;
1	Casey Grandma	customer@cabago.ph	09123456789	$2b$12$HDlfvY67kP2ByOdWRKrEp.3HdQw2Nfm5DfzNBnU/AIrt98on07l2S	1	t	2026-10-25 07:42:11.07549
2	Amber Goodbasket	owner@cabago.ph	09123456781	$2b$12$YyjPWNZIDjc5zuIFoNj/h.q8ZZnDMZSQGTtZFjDn4ba4fyN.gItvu	2	t	2026-10-25 07:42:11.342649
3	Rocky Patrolla	rider@cabago.ph	09123456782	$2b$12$uSJzGii8XaKuz.CBwzY7NO0HZLCHOqDzGBUbmgZqxLiLxcLvHIv/e	3	t	2026-10-25 07:42:11.598928
4	CabaGo Admin	admin@cabago.ph	09123456780	$2b$12$vjRDqhT2AJiiWTwGRynUI.zklggpJT3TnrXcNXnJSi1VupUlyaUGG	4	t	2026-10-25 07:42:11.86454
5	Smoke Tester	smoke@test.ph	+639171112233	$2b$12$ashwSk9IBePsAjtyARcSve7H07MuddIpAbas9U2cQcCBWvT3wUVym	1	t	2026-10-25 07:42:18.792138
8	No Addr	noaddr52686@test.ph	+639170002222	$2b$12$S4M8DElJapY/ixSsq6ige.j89eoib9fXhcFDwUGzqKq6ZJlr9KQEG	1	t	2026-10-25 15:10:21.08226
\.


--
-- Name: addresses_id_seq; Type: SEQUENCE SET; Schema: public; Owner: postgres
--

SELECT pg_catalog.setval('public.addresses_id_seq', 3, true);


--
-- Name: barangays_id_seq; Type: SEQUENCE SET; Schema: public; Owner: postgres
--

SELECT pg_catalog.setval('public.barangays_id_seq', 32, true);


--
-- Name: cart_items_id_seq; Type: SEQUENCE SET; Schema: public; Owner: postgres
--

SELECT pg_catalog.setval('public.cart_items_id_seq', 9, true);


--
-- Name: carts_id_seq; Type: SEQUENCE SET; Schema: public; Owner: postgres
--

SELECT pg_catalog.setval('public.carts_id_seq', 2, true);


--
-- Name: categories_id_seq; Type: SEQUENCE SET; Schema: public; Owner: postgres
--

SELECT pg_catalog.setval('public.categories_id_seq', 6, true);


--
-- Name: deliveries_id_seq; Type: SEQUENCE SET; Schema: public; Owner: postgres
--

SELECT pg_catalog.setval('public.deliveries_id_seq', 6, true);


--
-- Name: menu_items_id_seq; Type: SEQUENCE SET; Schema: public; Owner: postgres
--

SELECT pg_catalog.setval('public.menu_items_id_seq', 12, true);


--
-- Name: order_items_id_seq; Type: SEQUENCE SET; Schema: public; Owner: postgres
--

SELECT pg_catalog.setval('public.order_items_id_seq', 9, true);


--
-- Name: order_status_history_id_seq; Type: SEQUENCE SET; Schema: public; Owner: postgres
--

SELECT pg_catalog.setval('public.order_status_history_id_seq', 38, true);


--
-- Name: orders_id_seq; Type: SEQUENCE SET; Schema: public; Owner: postgres
--

SELECT pg_catalog.setval('public.orders_id_seq', 8, true);


--
-- Name: payments_id_seq; Type: SEQUENCE SET; Schema: public; Owner: postgres
--

SELECT pg_catalog.setval('public.payments_id_seq', 8, true);


--
-- Name: restaurants_id_seq; Type: SEQUENCE SET; Schema: public; Owner: postgres
--

SELECT pg_catalog.setval('public.restaurants_id_seq', 5, true);


--
-- Name: reviews_id_seq; Type: SEQUENCE SET; Schema: public; Owner: postgres
--

SELECT pg_catalog.setval('public.reviews_id_seq', 6, true);


--
-- Name: riders_id_seq; Type: SEQUENCE SET; Schema: public; Owner: postgres
--

SELECT pg_catalog.setval('public.riders_id_seq', 1, true);


--
-- Name: roles_id_seq; Type: SEQUENCE SET; Schema: public; Owner: postgres
--

SELECT pg_catalog.setval('public.roles_id_seq', 4, true);


--
-- Name: users_id_seq; Type: SEQUENCE SET; Schema: public; Owner: postgres
--

SELECT pg_catalog.setval('public.users_id_seq', 8, true);


--
-- Name: addresses addresses_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.addresses
    ADD CONSTRAINT addresses_pkey PRIMARY KEY (id);


--
-- Name: alembic_version alembic_version_pkc; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.alembic_version
    ADD CONSTRAINT alembic_version_pkc PRIMARY KEY (version_num);


--
-- Name: app_settings app_settings_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.app_settings
    ADD CONSTRAINT app_settings_pkey PRIMARY KEY (key);


--
-- Name: barangays barangays_name_key; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.barangays
    ADD CONSTRAINT barangays_name_key UNIQUE (name);


--
-- Name: barangays barangays_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.barangays
    ADD CONSTRAINT barangays_pkey PRIMARY KEY (id);


--
-- Name: cart_items cart_items_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.cart_items
    ADD CONSTRAINT cart_items_pkey PRIMARY KEY (id);


--
-- Name: carts carts_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.carts
    ADD CONSTRAINT carts_pkey PRIMARY KEY (id);


--
-- Name: carts carts_user_id_key; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.carts
    ADD CONSTRAINT carts_user_id_key UNIQUE (user_id);


--
-- Name: categories categories_name_key; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.categories
    ADD CONSTRAINT categories_name_key UNIQUE (name);


--
-- Name: categories categories_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.categories
    ADD CONSTRAINT categories_pkey PRIMARY KEY (id);


--
-- Name: deliveries deliveries_order_id_key; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.deliveries
    ADD CONSTRAINT deliveries_order_id_key UNIQUE (order_id);


--
-- Name: deliveries deliveries_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.deliveries
    ADD CONSTRAINT deliveries_pkey PRIMARY KEY (id);


--
-- Name: delivery_modes delivery_modes_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.delivery_modes
    ADD CONSTRAINT delivery_modes_pkey PRIMARY KEY (restaurant_id);


--
-- Name: favorites favorites_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.favorites
    ADD CONSTRAINT favorites_pkey PRIMARY KEY (user_id, restaurant_id);


--
-- Name: menu_items menu_items_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.menu_items
    ADD CONSTRAINT menu_items_pkey PRIMARY KEY (id);


--
-- Name: order_items order_items_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.order_items
    ADD CONSTRAINT order_items_pkey PRIMARY KEY (id);


--
-- Name: order_status_history order_status_history_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.order_status_history
    ADD CONSTRAINT order_status_history_pkey PRIMARY KEY (id);


--
-- Name: orders orders_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.orders
    ADD CONSTRAINT orders_pkey PRIMARY KEY (id);


--
-- Name: payments payments_order_id_key; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.payments
    ADD CONSTRAINT payments_order_id_key UNIQUE (order_id);


--
-- Name: payments payments_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.payments
    ADD CONSTRAINT payments_pkey PRIMARY KEY (id);


--
-- Name: promo_codes promo_codes_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.promo_codes
    ADD CONSTRAINT promo_codes_pkey PRIMARY KEY (code);


--
-- Name: restaurants restaurants_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.restaurants
    ADD CONSTRAINT restaurants_pkey PRIMARY KEY (id);


--
-- Name: reviews reviews_order_id_key; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.reviews
    ADD CONSTRAINT reviews_order_id_key UNIQUE (order_id);


--
-- Name: reviews reviews_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.reviews
    ADD CONSTRAINT reviews_pkey PRIMARY KEY (id);


--
-- Name: riders riders_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.riders
    ADD CONSTRAINT riders_pkey PRIMARY KEY (id);


--
-- Name: riders riders_user_id_key; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.riders
    ADD CONSTRAINT riders_user_id_key UNIQUE (user_id);


--
-- Name: roles roles_name_key; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.roles
    ADD CONSTRAINT roles_name_key UNIQUE (name);


--
-- Name: roles roles_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.roles
    ADD CONSTRAINT roles_pkey PRIMARY KEY (id);


--
-- Name: cart_items uq_cart_item; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.cart_items
    ADD CONSTRAINT uq_cart_item UNIQUE (cart_id, menu_item_id);


--
-- Name: users users_email_key; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.users
    ADD CONSTRAINT users_email_key UNIQUE (email);


--
-- Name: users users_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.users
    ADD CONSTRAINT users_pkey PRIMARY KEY (id);


--
-- Name: ix_addresses_user_id; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX ix_addresses_user_id ON public.addresses USING btree (user_id);


--
-- Name: ix_cart_items_cart_id; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX ix_cart_items_cart_id ON public.cart_items USING btree (cart_id);


--
-- Name: ix_deliveries_rider_id; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX ix_deliveries_rider_id ON public.deliveries USING btree (rider_id);


--
-- Name: ix_menu_items_restaurant_id; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX ix_menu_items_restaurant_id ON public.menu_items USING btree (restaurant_id);


--
-- Name: ix_order_items_order_id; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX ix_order_items_order_id ON public.order_items USING btree (order_id);


--
-- Name: ix_order_status_history_order_id; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX ix_order_status_history_order_id ON public.order_status_history USING btree (order_id);


--
-- Name: ix_orders_placed_at; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX ix_orders_placed_at ON public.orders USING btree (placed_at);


--
-- Name: ix_orders_restaurant_id; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX ix_orders_restaurant_id ON public.orders USING btree (restaurant_id);


--
-- Name: ix_orders_status; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX ix_orders_status ON public.orders USING btree (status);


--
-- Name: ix_orders_user_id; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX ix_orders_user_id ON public.orders USING btree (user_id);


--
-- Name: ix_restaurants_category_id; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX ix_restaurants_category_id ON public.restaurants USING btree (category_id);


--
-- Name: ix_reviews_restaurant_id; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX ix_reviews_restaurant_id ON public.reviews USING btree (restaurant_id);


--
-- Name: ix_reviews_user_id; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX ix_reviews_user_id ON public.reviews USING btree (user_id);


--
-- Name: ix_users_role_id; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX ix_users_role_id ON public.users USING btree (role_id);


--
-- Name: addresses addresses_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.addresses
    ADD CONSTRAINT addresses_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.users(id);


--
-- Name: cart_items cart_items_cart_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.cart_items
    ADD CONSTRAINT cart_items_cart_id_fkey FOREIGN KEY (cart_id) REFERENCES public.carts(id);


--
-- Name: cart_items cart_items_menu_item_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.cart_items
    ADD CONSTRAINT cart_items_menu_item_id_fkey FOREIGN KEY (menu_item_id) REFERENCES public.menu_items(id);


--
-- Name: carts carts_restaurant_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.carts
    ADD CONSTRAINT carts_restaurant_id_fkey FOREIGN KEY (restaurant_id) REFERENCES public.restaurants(id);


--
-- Name: carts carts_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.carts
    ADD CONSTRAINT carts_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.users(id);


--
-- Name: deliveries deliveries_order_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.deliveries
    ADD CONSTRAINT deliveries_order_id_fkey FOREIGN KEY (order_id) REFERENCES public.orders(id);


--
-- Name: deliveries deliveries_rider_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.deliveries
    ADD CONSTRAINT deliveries_rider_id_fkey FOREIGN KEY (rider_id) REFERENCES public.riders(id);


--
-- Name: delivery_modes delivery_modes_restaurant_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.delivery_modes
    ADD CONSTRAINT delivery_modes_restaurant_id_fkey FOREIGN KEY (restaurant_id) REFERENCES public.restaurants(id);


--
-- Name: favorites favorites_restaurant_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.favorites
    ADD CONSTRAINT favorites_restaurant_id_fkey FOREIGN KEY (restaurant_id) REFERENCES public.restaurants(id);


--
-- Name: favorites favorites_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.favorites
    ADD CONSTRAINT favorites_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.users(id);


--
-- Name: menu_items menu_items_restaurant_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.menu_items
    ADD CONSTRAINT menu_items_restaurant_id_fkey FOREIGN KEY (restaurant_id) REFERENCES public.restaurants(id);


--
-- Name: order_items order_items_menu_item_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.order_items
    ADD CONSTRAINT order_items_menu_item_id_fkey FOREIGN KEY (menu_item_id) REFERENCES public.menu_items(id);


--
-- Name: order_items order_items_order_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.order_items
    ADD CONSTRAINT order_items_order_id_fkey FOREIGN KEY (order_id) REFERENCES public.orders(id);


--
-- Name: order_status_history order_status_history_order_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.order_status_history
    ADD CONSTRAINT order_status_history_order_id_fkey FOREIGN KEY (order_id) REFERENCES public.orders(id);


--
-- Name: orders orders_address_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.orders
    ADD CONSTRAINT orders_address_id_fkey FOREIGN KEY (address_id) REFERENCES public.addresses(id);


--
-- Name: orders orders_restaurant_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.orders
    ADD CONSTRAINT orders_restaurant_id_fkey FOREIGN KEY (restaurant_id) REFERENCES public.restaurants(id);


--
-- Name: orders orders_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.orders
    ADD CONSTRAINT orders_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.users(id);


--
-- Name: payments payments_order_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.payments
    ADD CONSTRAINT payments_order_id_fkey FOREIGN KEY (order_id) REFERENCES public.orders(id);


--
-- Name: restaurants restaurants_category_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.restaurants
    ADD CONSTRAINT restaurants_category_id_fkey FOREIGN KEY (category_id) REFERENCES public.categories(id);


--
-- Name: restaurants restaurants_owner_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.restaurants
    ADD CONSTRAINT restaurants_owner_user_id_fkey FOREIGN KEY (owner_user_id) REFERENCES public.users(id);


--
-- Name: reviews reviews_order_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.reviews
    ADD CONSTRAINT reviews_order_id_fkey FOREIGN KEY (order_id) REFERENCES public.orders(id);


--
-- Name: reviews reviews_restaurant_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.reviews
    ADD CONSTRAINT reviews_restaurant_id_fkey FOREIGN KEY (restaurant_id) REFERENCES public.restaurants(id);


--
-- Name: reviews reviews_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.reviews
    ADD CONSTRAINT reviews_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.users(id);


--
-- Name: riders riders_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.riders
    ADD CONSTRAINT riders_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.users(id);


--
-- Name: users users_role_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.users
    ADD CONSTRAINT users_role_id_fkey FOREIGN KEY (role_id) REFERENCES public.roles(id);


--
-- PostgreSQL database dump complete
--

\unrestrict d0O10mb0TR8uHssMXUwHMRKXZAmXUV2k3qFiOY0NerxlTk84x6oAsptU0j1hJuQ

