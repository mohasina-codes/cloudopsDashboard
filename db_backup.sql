--
-- PostgreSQL database dump
--

\restrict 63OzCKJg7UcTz29HbaQWih5coevifmgxHo4X0LKblWtyRi45GPcbjOl5J7FFfBc

-- Dumped from database version 16.15
-- Dumped by pg_dump version 16.15

SET statement_timeout = 0;
SET lock_timeout = 0;
SET idle_in_transaction_session_timeout = 0;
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
-- Name: tasks; Type: TABLE; Schema: public; Owner: task_user
--

CREATE TABLE public.tasks (
    id integer NOT NULL,
    user_id integer NOT NULL,
    title character varying(255) NOT NULL,
    description text,
    status character varying(20) DEFAULT 'pending'::character varying NOT NULL,
    priority character varying(20) DEFAULT 'medium'::character varying NOT NULL,
    due_date timestamp with time zone,
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP,
    updated_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT tasks_priority_check CHECK (((priority)::text = ANY ((ARRAY['low'::character varying, 'medium'::character varying, 'high'::character varying])::text[]))),
    CONSTRAINT tasks_status_check CHECK (((status)::text = ANY ((ARRAY['pending'::character varying, 'in_progress'::character varying, 'completed'::character varying])::text[])))
);


ALTER TABLE public.tasks OWNER TO task_user;

--
-- Name: tasks_id_seq; Type: SEQUENCE; Schema: public; Owner: task_user
--

CREATE SEQUENCE public.tasks_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.tasks_id_seq OWNER TO task_user;

--
-- Name: tasks_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: task_user
--

ALTER SEQUENCE public.tasks_id_seq OWNED BY public.tasks.id;


--
-- Name: users; Type: TABLE; Schema: public; Owner: task_user
--

CREATE TABLE public.users (
    id integer NOT NULL,
    name character varying(255) NOT NULL,
    email character varying(255) NOT NULL,
    password_hash character varying(255) NOT NULL,
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP
);


ALTER TABLE public.users OWNER TO task_user;

--
-- Name: users_id_seq; Type: SEQUENCE; Schema: public; Owner: task_user
--

CREATE SEQUENCE public.users_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.users_id_seq OWNER TO task_user;

--
-- Name: users_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: task_user
--

ALTER SEQUENCE public.users_id_seq OWNED BY public.users.id;


--
-- Name: tasks id; Type: DEFAULT; Schema: public; Owner: task_user
--

ALTER TABLE ONLY public.tasks ALTER COLUMN id SET DEFAULT nextval('public.tasks_id_seq'::regclass);


--
-- Name: users id; Type: DEFAULT; Schema: public; Owner: task_user
--

ALTER TABLE ONLY public.users ALTER COLUMN id SET DEFAULT nextval('public.users_id_seq'::regclass);


--
-- Data for Name: tasks; Type: TABLE DATA; Schema: public; Owner: task_user
--

COPY public.tasks (id, user_id, title, description, status, priority, due_date, created_at, updated_at) FROM stdin;
2	3	Review System Architecture Design	Analyze system boundaries, layer separation, and API interfaces for the project.	completed	high	2026-09-28 22:14:01.732+00	2026-10-01 22:14:01.73406+00	2026-10-01 22:14:01.73406+00
3	3	Configure PostgreSQL Connection Pooling	Verify pool limits, idle client timeouts, and connection retry logic.	completed	medium	2026-09-28 22:14:01.732+00	2026-10-01 22:14:01.737807+00	2026-10-01 22:14:01.737807+00
4	3	Implement User Authentication Service	Provide secure registration and login using JWT tokens and bcrypt password hashing.	in_progress	high	2026-10-02 22:14:01.732+00	2026-10-01 22:14:01.740162+00	2026-10-01 22:14:01.740162+00
5	3	Implement Task Filtering and Pagination	Build backend query builder supporting status, priority, search text, and pagination.	in_progress	medium	2026-10-02 22:14:01.732+00	2026-10-01 22:14:01.743064+00	2026-10-01 22:14:01.743064+00
6	3	Resolve Overdue Bug Reports	Audit critical bug reports and fix any identified edge-cases.	pending	high	2026-09-28 22:14:01.732+00	2026-10-01 22:14:01.745089+00	2026-10-01 22:14:01.745089+00
7	3	Set up Dashboard Statistics Visuals	Create responsive overview cards and progress bars with pure CSS styling.	pending	medium	2026-10-08 22:14:01.732+00	2026-10-01 22:14:01.747107+00	2026-10-01 22:14:01.747107+00
8	3	Write Unit and Integration Tests	Cover auth, task CRUD, ownership isolation, filtering, and stats with Jest.	pending	high	2026-10-08 22:14:01.732+00	2026-10-01 22:14:01.74939+00	2026-10-01 22:14:01.74939+00
9	3	Update Project Documentation and README	Document architecture, API endpoints, setup guide, and demo credentials.	pending	low	2026-10-31 22:14:01.732+00	2026-10-01 22:14:01.751455+00	2026-10-01 22:14:01.751455+00
10	3	by bhargav	test1	pending	medium	1111-11-11 00:00:00+00	2026-10-03 19:36:31.243969+00	2026-10-03 19:36:31.243969+00
\.


--
-- Data for Name: users; Type: TABLE DATA; Schema: public; Owner: task_user
--

COPY public.users (id, name, email, password_hash, created_at) FROM stdin;
3	Demo User	demo@example.com	$2b$10$5HX8Zek4Xo7o1jXxhH5TS.DHQTyCW1tlxgBFISCDOrqNLABSWgtee	2026-10-01 22:14:01.730046+00
\.


--
-- Name: tasks_id_seq; Type: SEQUENCE SET; Schema: public; Owner: task_user
--

SELECT pg_catalog.setval('public.tasks_id_seq', 10, true);


--
-- Name: users_id_seq; Type: SEQUENCE SET; Schema: public; Owner: task_user
--

SELECT pg_catalog.setval('public.users_id_seq', 3, true);


--
-- Name: tasks tasks_pkey; Type: CONSTRAINT; Schema: public; Owner: task_user
--

ALTER TABLE ONLY public.tasks
    ADD CONSTRAINT tasks_pkey PRIMARY KEY (id);


--
-- Name: users users_email_key; Type: CONSTRAINT; Schema: public; Owner: task_user
--

ALTER TABLE ONLY public.users
    ADD CONSTRAINT users_email_key UNIQUE (email);


--
-- Name: users users_pkey; Type: CONSTRAINT; Schema: public; Owner: task_user
--

ALTER TABLE ONLY public.users
    ADD CONSTRAINT users_pkey PRIMARY KEY (id);


--
-- Name: idx_tasks_due_date; Type: INDEX; Schema: public; Owner: task_user
--

CREATE INDEX idx_tasks_due_date ON public.tasks USING btree (due_date);


--
-- Name: idx_tasks_priority; Type: INDEX; Schema: public; Owner: task_user
--

CREATE INDEX idx_tasks_priority ON public.tasks USING btree (priority);


--
-- Name: idx_tasks_status; Type: INDEX; Schema: public; Owner: task_user
--

CREATE INDEX idx_tasks_status ON public.tasks USING btree (status);


--
-- Name: idx_tasks_user_id; Type: INDEX; Schema: public; Owner: task_user
--

CREATE INDEX idx_tasks_user_id ON public.tasks USING btree (user_id);


--
-- Name: idx_users_email; Type: INDEX; Schema: public; Owner: task_user
--

CREATE INDEX idx_users_email ON public.users USING btree (email);


--
-- Name: tasks tasks_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: task_user
--

ALTER TABLE ONLY public.tasks
    ADD CONSTRAINT tasks_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.users(id) ON DELETE CASCADE;


--
-- PostgreSQL database dump complete
--

\unrestrict 63OzCKJg7UcTz29HbaQWih5coevifmgxHo4X0LKblWtyRi45GPcbjOl5J7FFfBc

