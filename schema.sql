-- ============================================================
-- منصة الصحة الرقمية — مخطط قاعدة البيانات الكامل
-- PostgreSQL 15+
-- ============================================================

-- Extensions
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";
CREATE EXTENSION IF NOT EXISTS "pgcrypto";

-- ============================================================
-- ENUMS
-- ============================================================

CREATE TYPE user_role AS ENUM ('patient', 'doctor', 'pharmacist', 'admin');
CREATE TYPE user_status AS ENUM ('active', 'inactive', 'suspended', 'pending_verification');
CREATE TYPE gender AS ENUM ('male', 'female');
CREATE TYPE health_sector AS ENUM ('weight', 'hair', 'mens_health');
CREATE TYPE consultation_status AS ENUM ('scheduled', 'in_progress', 'completed', 'cancelled', 'no_show');
CREATE TYPE consultation_type AS ENUM ('video', 'text', 'follow_up');
CREATE TYPE prescription_status AS ENUM ('pending', 'approved', 'dispensed', 'cancelled');
CREATE TYPE order_status AS ENUM ('pending', 'confirmed', 'preparing', 'shipped', 'delivered', 'cancelled', 'refunded');
CREATE TYPE payment_status AS ENUM ('pending', 'completed', 'failed', 'refunded');
CREATE TYPE payment_method AS ENUM ('credit_card', 'debit_card', 'apple_pay', 'stc_pay', 'mada');
CREATE TYPE subscription_plan AS ENUM ('starter', 'core', 'premium', 'elite');
CREATE TYPE subscription_status AS ENUM ('active', 'paused', 'cancelled', 'expired');
CREATE TYPE notification_type AS ENUM ('appointment', 'prescription', 'order', 'reminder', 'promotion', 'system');
CREATE TYPE notification_channel AS ENUM ('push', 'sms', 'email', 'whatsapp');
CREATE TYPE severity_level AS ENUM ('mild', 'moderate', 'severe');
CREATE TYPE hair_loss_pattern AS ENUM ('androgenetic', 'alopecia_areata', 'telogen_effluvium', 'other');
CREATE TYPE erectile_severity AS ENUM ('none', 'mild', 'moderate', 'severe', 'complete');
CREATE TYPE content_type AS ENUM ('article', 'video', 'guide', 'faq');

-- ============================================================
-- CORE USERS
-- ============================================================

CREATE TABLE users (
    id              UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    phone           VARCHAR(20) UNIQUE NOT NULL,
    email           VARCHAR(255) UNIQUE,
    password_hash   TEXT NOT NULL,
    role            user_role NOT NULL DEFAULT 'patient',
    status          user_status NOT NULL DEFAULT 'pending_verification',
    full_name       VARCHAR(255) NOT NULL,
    gender          gender,
    date_of_birth   DATE,
    nationality     VARCHAR(3) DEFAULT 'SAU',
    national_id     VARCHAR(20) UNIQUE,
    preferred_lang  VARCHAR(5) DEFAULT 'ar',
    timezone        VARCHAR(50) DEFAULT 'Asia/Riyadh',
    avatar_url      TEXT,
    device_tokens   JSONB DEFAULT '[]',         -- push notification tokens
    last_login_at   TIMESTAMPTZ,
    email_verified  BOOLEAN DEFAULT FALSE,
    phone_verified  BOOLEAN DEFAULT FALSE,
    created_at      TIMESTAMPTZ DEFAULT NOW(),
    updated_at      TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX idx_users_phone ON users(phone);
CREATE INDEX idx_users_email ON users(email);
CREATE INDEX idx_users_role ON users(role);
CREATE INDEX idx_users_status ON users(status);

-- ============================================================
-- OTP / VERIFICATION
-- ============================================================

CREATE TABLE otp_codes (
    id          UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    user_id     UUID REFERENCES users(id) ON DELETE CASCADE,
    phone       VARCHAR(20),
    email       VARCHAR(255),
    code        VARCHAR(6) NOT NULL,
    purpose     VARCHAR(50) NOT NULL,  -- login, verify_phone, reset_password
    expires_at  TIMESTAMPTZ NOT NULL,
    used        BOOLEAN DEFAULT FALSE,
    attempts    INT DEFAULT 0,
    created_at  TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX idx_otp_phone ON otp_codes(phone, purpose);

-- ============================================================
-- PATIENT PROFILES
-- ============================================================

CREATE TABLE patient_profiles (
    id              UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    user_id         UUID UNIQUE REFERENCES users(id) ON DELETE CASCADE,
    height_cm       DECIMAL(5,2),
    weight_kg       DECIMAL(5,2),
    blood_type      VARCHAR(5),
    chronic_diseases JSONB DEFAULT '[]',        -- diabetes, hypertension, etc.
    current_medications JSONB DEFAULT '[]',
    allergies       JSONB DEFAULT '[]',
    family_history  JSONB DEFAULT '{}',
    lifestyle       JSONB DEFAULT '{}',         -- smoking, activity level, diet
    sectors         health_sector[] DEFAULT '{}', -- subscribed sectors
    emergency_contact JSONB,
    address         JSONB,                       -- {city, district, street, postal}
    created_at      TIMESTAMPTZ DEFAULT NOW(),
    updated_at      TIMESTAMPTZ DEFAULT NOW()
);

-- Weight Management Profile
CREATE TABLE weight_profiles (
    id                  UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    patient_id          UUID UNIQUE REFERENCES patient_profiles(id) ON DELETE CASCADE,
    target_weight_kg    DECIMAL(5,2),
    target_date         DATE,
    diet_type           VARCHAR(50),            -- keto, balanced, mediterranean
    activity_level      VARCHAR(20),            -- sedentary, light, moderate, active
    glp1_eligible       BOOLEAN DEFAULT FALSE,
    glp1_prescribed     BOOLEAN DEFAULT FALSE,
    calorie_goal        INT,
    protein_goal_g      INT,
    previous_attempts   JSONB DEFAULT '[]',
    contraindications   JSONB DEFAULT '[]',
    created_at          TIMESTAMPTZ DEFAULT NOW(),
    updated_at          TIMESTAMPTZ DEFAULT NOW()
);

-- Hair Profile
CREATE TABLE hair_profiles (
    id                  UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    patient_id          UUID UNIQUE REFERENCES patient_profiles(id) ON DELETE CASCADE,
    norwood_scale       INT CHECK (norwood_scale BETWEEN 1 AND 7),
    hair_loss_pattern   hair_loss_pattern,
    duration_months     INT,
    family_history_baldness BOOLEAN,
    ai_diagnosis        JSONB,                  -- AI analysis result
    photos              JSONB DEFAULT '[]',     -- S3 URLs with timestamps
    minoxidil_use       BOOLEAN DEFAULT FALSE,
    finasteride_use     BOOLEAN DEFAULT FALSE,
    treatment_start     DATE,
    last_photo_date     DATE,
    created_at          TIMESTAMPTZ DEFAULT NOW(),
    updated_at          TIMESTAMPTZ DEFAULT NOW()
);

-- Men's Health Profile
CREATE TABLE mens_health_profiles (
    id                      UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    patient_id              UUID UNIQUE REFERENCES patient_profiles(id) ON DELETE CASCADE,
    -- Erectile Dysfunction
    ed_severity             erectile_severity DEFAULT 'none',
    ed_iief_score           INT,                -- International Index of Erectile Function
    ed_onset_months         INT,
    -- PE
    pe_present              BOOLEAN DEFAULT FALSE,
    pe_duration_seconds     INT,
    -- Testosterone
    testosterone_level_nmol DECIMAL(6,2),
    testosterone_tested_at  DATE,
    -- Prostate
    psa_level               DECIMAL(6,2),
    psa_tested_at           DATE,
    prostate_symptoms       JSONB DEFAULT '{}',
    -- General
    sexual_activity_freq    VARCHAR(30),
    libido_level            INT CHECK (libido_level BETWEEN 1 AND 10),
    relationship_status     VARCHAR(30),
    created_at              TIMESTAMPTZ DEFAULT NOW(),
    updated_at              TIMESTAMPTZ DEFAULT NOW()
);

-- Weight Tracking
CREATE TABLE weight_logs (
    id          UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    patient_id  UUID REFERENCES patient_profiles(id) ON DELETE CASCADE,
    weight_kg   DECIMAL(5,2) NOT NULL,
    bmi         DECIMAL(5,2),
    body_fat_pct DECIMAL(5,2),
    waist_cm    DECIMAL(5,2),
    logged_at   TIMESTAMPTZ DEFAULT NOW(),
    source      VARCHAR(30) DEFAULT 'manual'    -- manual, smart_scale, wearable
);

CREATE INDEX idx_weight_logs_patient ON weight_logs(patient_id, logged_at DESC);

-- ============================================================
-- DOCTORS
-- ============================================================

CREATE TABLE doctor_profiles (
    id                  UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    user_id             UUID UNIQUE REFERENCES users(id) ON DELETE CASCADE,
    license_number      VARCHAR(50) UNIQUE NOT NULL,  -- SCFHS license
    specializations     health_sector[] NOT NULL,
    sub_specialty       VARCHAR(255),
    years_experience    INT,
    bio                 TEXT,
    bio_en              TEXT,
    consultation_fee    DECIMAL(10,2) NOT NULL,
    follow_up_fee       DECIMAL(10,2),
    available_slots     JSONB DEFAULT '{}',      -- weekly schedule
    languages           VARCHAR(10)[] DEFAULT '{ar}',
    rating              DECIMAL(3,2) DEFAULT 0,
    total_reviews       INT DEFAULT 0,
    total_consultations INT DEFAULT 0,
    is_available        BOOLEAN DEFAULT TRUE,
    can_prescribe       BOOLEAN DEFAULT TRUE,
    verification_status VARCHAR(20) DEFAULT 'pending',  -- pending, verified, rejected
    documents           JSONB DEFAULT '[]',      -- license copies, certificates
    bank_details        JSONB,                   -- for payouts (encrypted)
    created_at          TIMESTAMPTZ DEFAULT NOW(),
    updated_at          TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX idx_doctors_sector ON doctor_profiles USING GIN(specializations);
CREATE INDEX idx_doctors_rating ON doctor_profiles(rating DESC);

-- Doctor Availability
CREATE TABLE doctor_availability (
    id          UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    doctor_id   UUID REFERENCES doctor_profiles(id) ON DELETE CASCADE,
    day_of_week INT NOT NULL CHECK (day_of_week BETWEEN 0 AND 6),
    start_time  TIME NOT NULL,
    end_time    TIME NOT NULL,
    is_active   BOOLEAN DEFAULT TRUE,
    slot_duration_min INT DEFAULT 30
);

CREATE INDEX idx_availability_doctor ON doctor_availability(doctor_id, day_of_week);

-- Doctor Blocked Times
CREATE TABLE doctor_blocked_times (
    id          UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    doctor_id   UUID REFERENCES doctor_profiles(id) ON DELETE CASCADE,
    blocked_from TIMESTAMPTZ NOT NULL,
    blocked_to  TIMESTAMPTZ NOT NULL,
    reason      VARCHAR(100)
);

-- ============================================================
-- CONSULTATIONS
-- ============================================================

CREATE TABLE consultations (
    id              UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    patient_id      UUID REFERENCES patient_profiles(id) ON DELETE RESTRICT,
    doctor_id       UUID REFERENCES doctor_profiles(id) ON DELETE RESTRICT,
    sector          health_sector NOT NULL,
    type            consultation_type NOT NULL DEFAULT 'video',
    status          consultation_status NOT NULL DEFAULT 'scheduled',
    scheduled_at    TIMESTAMPTZ NOT NULL,
    started_at      TIMESTAMPTZ,
    ended_at        TIMESTAMPTZ,
    duration_min    INT,
    video_room_id   VARCHAR(255),               -- Agora/Daily.co room
    video_room_token TEXT,
    chief_complaint TEXT,
    notes           TEXT,                        -- doctor notes
    doctor_summary  TEXT,
    follow_up_date  DATE,
    is_follow_up    BOOLEAN DEFAULT FALSE,
    parent_consultation_id UUID REFERENCES consultations(id),
    fee             DECIMAL(10,2) NOT NULL,
    rating          INT CHECK (rating BETWEEN 1 AND 5),
    review          TEXT,
    created_at      TIMESTAMPTZ DEFAULT NOW(),
    updated_at      TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX idx_consultations_patient ON consultations(patient_id, scheduled_at DESC);
CREATE INDEX idx_consultations_doctor ON consultations(doctor_id, scheduled_at DESC);
CREATE INDEX idx_consultations_status ON consultations(status, scheduled_at);

-- Consultation Messages (Chat within consultation)
CREATE TABLE consultation_messages (
    id              UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    consultation_id UUID REFERENCES consultations(id) ON DELETE CASCADE,
    sender_id       UUID REFERENCES users(id),
    message         TEXT,
    attachments     JSONB DEFAULT '[]',
    is_read         BOOLEAN DEFAULT FALSE,
    created_at      TIMESTAMPTZ DEFAULT NOW()
);

-- ============================================================
-- PRESCRIPTIONS
-- ============================================================

CREATE TABLE prescriptions (
    id              UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    consultation_id UUID REFERENCES consultations(id) ON DELETE RESTRICT,
    patient_id      UUID REFERENCES patient_profiles(id),
    doctor_id       UUID REFERENCES doctor_profiles(id),
    sector          health_sector NOT NULL,
    status          prescription_status DEFAULT 'pending',
    medications     JSONB NOT NULL,              -- [{name, dosage, frequency, duration, instructions}]
    notes           TEXT,
    valid_until     DATE,
    dispensed_at    TIMESTAMPTZ,
    dispensed_by    UUID REFERENCES users(id),  -- pharmacist
    created_at      TIMESTAMPTZ DEFAULT NOW(),
    updated_at      TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX idx_prescriptions_patient ON prescriptions(patient_id, created_at DESC);

-- ============================================================
-- PRODUCTS & PHARMACY
-- ============================================================

CREATE TABLE categories (
    id          UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    name_ar     VARCHAR(255) NOT NULL,
    name_en     VARCHAR(255) NOT NULL,
    slug        VARCHAR(255) UNIQUE NOT NULL,
    sector      health_sector,
    parent_id   UUID REFERENCES categories(id),
    icon_url    TEXT,
    sort_order  INT DEFAULT 0,
    is_active   BOOLEAN DEFAULT TRUE
);

CREATE TABLE products (
    id                  UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    category_id         UUID REFERENCES categories(id),
    sector              health_sector NOT NULL,
    name_ar             VARCHAR(500) NOT NULL,
    name_en             VARCHAR(500),
    slug                VARCHAR(500) UNIQUE NOT NULL,
    description_ar      TEXT,
    description_en      TEXT,
    ingredients         JSONB DEFAULT '[]',
    usage_instructions  JSONB,                  -- {ar, en}
    images              JSONB DEFAULT '[]',     -- S3 URLs
    price               DECIMAL(10,2) NOT NULL,
    discount_price      DECIMAL(10,2),
    discount_ends_at    TIMESTAMPTZ,
    sku                 VARCHAR(100) UNIQUE,
    barcode             VARCHAR(100),
    stock_qty           INT DEFAULT 0,
    low_stock_threshold INT DEFAULT 10,
    requires_prescription BOOLEAN DEFAULT FALSE,
    is_compounded       BOOLEAN DEFAULT FALSE,  -- صيدلية تركيب
    is_supplement       BOOLEAN DEFAULT FALSE,
    is_otc              BOOLEAN DEFAULT FALSE,
    sfda_approved       BOOLEAN DEFAULT FALSE,
    sfda_reg_number     VARCHAR(50),
    manufacturer        VARCHAR(255),
    origin_country      VARCHAR(3),
    weight_grams        DECIMAL(8,2),
    shelf_life_days     INT,
    storage_temp        VARCHAR(50),            -- e.g. "2-8°C" for refrigerated
    is_active           BOOLEAN DEFAULT TRUE,
    rating              DECIMAL(3,2) DEFAULT 0,
    total_reviews       INT DEFAULT 0,
    total_sold          INT DEFAULT 0,
    created_at          TIMESTAMPTZ DEFAULT NOW(),
    updated_at          TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX idx_products_sector ON products(sector, is_active);
CREATE INDEX idx_products_category ON products(category_id);
CREATE INDEX idx_products_price ON products(price);

-- Product Reviews
CREATE TABLE product_reviews (
    id          UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    product_id  UUID REFERENCES products(id) ON DELETE CASCADE,
    patient_id  UUID REFERENCES patient_profiles(id),
    rating      INT NOT NULL CHECK (rating BETWEEN 1 AND 5),
    title       VARCHAR(255),
    body        TEXT,
    verified_purchase BOOLEAN DEFAULT FALSE,
    is_approved BOOLEAN DEFAULT FALSE,
    created_at  TIMESTAMPTZ DEFAULT NOW()
);

-- ============================================================
-- ORDERS
-- ============================================================

CREATE TABLE orders (
    id                  UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    patient_id          UUID REFERENCES patient_profiles(id) ON DELETE RESTRICT,
    prescription_id     UUID REFERENCES prescriptions(id),
    status              order_status DEFAULT 'pending',
    items               JSONB NOT NULL,          -- [{product_id, qty, price, name}]
    subtotal            DECIMAL(10,2) NOT NULL,
    discount_amount     DECIMAL(10,2) DEFAULT 0,
    delivery_fee        DECIMAL(10,2) DEFAULT 0,
    tax_amount          DECIMAL(10,2) DEFAULT 0,
    total               DECIMAL(10,2) NOT NULL,
    coupon_code         VARCHAR(50),
    delivery_address    JSONB NOT NULL,
    delivery_notes      TEXT,
    estimated_delivery  TIMESTAMPTZ,
    tracking_number     VARCHAR(100),
    tracking_url        TEXT,
    delivered_at        TIMESTAMPTZ,
    requires_refrigeration BOOLEAN DEFAULT FALSE,
    created_at          TIMESTAMPTZ DEFAULT NOW(),
    updated_at          TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX idx_orders_patient ON orders(patient_id, created_at DESC);
CREATE INDEX idx_orders_status ON orders(status);

-- ============================================================
-- PAYMENTS
-- ============================================================

CREATE TABLE payments (
    id              UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    user_id         UUID REFERENCES users(id),
    order_id        UUID REFERENCES orders(id),
    consultation_id UUID REFERENCES consultations(id),
    subscription_id UUID,                        -- FK added after subscriptions table
    amount          DECIMAL(10,2) NOT NULL,
    currency        VARCHAR(3) DEFAULT 'SAR',
    status          payment_status DEFAULT 'pending',
    method          payment_method,
    gateway         VARCHAR(50),                 -- moyasar, tap, etc.
    gateway_tx_id   VARCHAR(255),
    gateway_response JSONB,
    refund_amount   DECIMAL(10,2),
    refunded_at     TIMESTAMPTZ,
    invoice_url     TEXT,
    created_at      TIMESTAMPTZ DEFAULT NOW(),
    updated_at      TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX idx_payments_user ON payments(user_id, created_at DESC);
CREATE INDEX idx_payments_status ON payments(status);

-- ============================================================
-- SUBSCRIPTIONS
-- ============================================================

CREATE TABLE subscription_plans_config (
    id              UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    name            subscription_plan NOT NULL,
    name_ar         VARCHAR(255) NOT NULL,
    price_monthly   DECIMAL(10,2) NOT NULL,
    price_yearly    DECIMAL(10,2),
    features        JSONB NOT NULL,              -- list of feature strings
    consultations_per_month INT DEFAULT 1,
    products_discount_pct INT DEFAULT 0,
    has_dedicated_doctor BOOLEAN DEFAULT FALSE,
    has_nutrition_plan BOOLEAN DEFAULT FALSE,
    has_exercise_plan BOOLEAN DEFAULT FALSE,
    is_active       BOOLEAN DEFAULT TRUE,
    sort_order      INT DEFAULT 0
);

CREATE TABLE subscriptions (
    id              UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    patient_id      UUID REFERENCES patient_profiles(id) ON DELETE RESTRICT,
    plan            subscription_plan NOT NULL,
    sectors         health_sector[] NOT NULL,
    status          subscription_status DEFAULT 'active',
    started_at      TIMESTAMPTZ DEFAULT NOW(),
    current_period_start TIMESTAMPTZ DEFAULT NOW(),
    current_period_end   TIMESTAMPTZ NOT NULL,
    cancelled_at    TIMESTAMPTZ,
    cancel_reason   TEXT,
    auto_renew      BOOLEAN DEFAULT TRUE,
    price           DECIMAL(10,2) NOT NULL,
    consultations_used  INT DEFAULT 0,
    consultations_limit INT NOT NULL,
    created_at      TIMESTAMPTZ DEFAULT NOW(),
    updated_at      TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX idx_subscriptions_patient ON subscriptions(patient_id, status);

-- Add FK to payments
ALTER TABLE payments ADD CONSTRAINT fk_payments_subscription
    FOREIGN KEY (subscription_id) REFERENCES subscriptions(id);

-- ============================================================
-- AI ASSESSMENTS
-- ============================================================

CREATE TABLE ai_assessments (
    id              UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    patient_id      UUID REFERENCES patient_profiles(id) ON DELETE CASCADE,
    sector          health_sector NOT NULL,
    questionnaire   JSONB NOT NULL,              -- questions and answers
    ai_analysis     JSONB,                       -- raw AI response
    recommendations JSONB DEFAULT '[]',          -- structured recs
    risk_score      DECIMAL(5,2),
    urgency_level   VARCHAR(20),                 -- routine, urgent, emergency
    suggested_doctor_specialty VARCHAR(100),
    photos_analyzed JSONB DEFAULT '[]',          -- for hair assessment
    model_version   VARCHAR(50),
    created_at      TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX idx_assessments_patient ON ai_assessments(patient_id, sector, created_at DESC);

-- AI Recommendations
CREATE TABLE ai_recommendations (
    id              UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    patient_id      UUID REFERENCES patient_profiles(id) ON DELETE CASCADE,
    assessment_id   UUID REFERENCES ai_assessments(id),
    sector          health_sector NOT NULL,
    rec_type        VARCHAR(50),                 -- product, lifestyle, consult, medication
    title_ar        TEXT NOT NULL,
    body_ar         TEXT,
    product_id      UUID REFERENCES products(id),
    priority        INT DEFAULT 5,
    is_dismissed    BOOLEAN DEFAULT FALSE,
    is_acted_on     BOOLEAN DEFAULT FALSE,
    expires_at      TIMESTAMPTZ,
    created_at      TIMESTAMPTZ DEFAULT NOW()
);

-- ============================================================
-- NUTRITION PLANS
-- ============================================================

CREATE TABLE nutrition_plans (
    id              UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    patient_id      UUID REFERENCES patient_profiles(id),
    created_by      UUID REFERENCES users(id),   -- doctor or nutritionist
    title           VARCHAR(255),
    daily_calories  INT,
    protein_g       INT,
    carbs_g         INT,
    fat_g           INT,
    meals           JSONB NOT NULL,              -- structured meal plan
    restrictions    JSONB DEFAULT '[]',
    valid_from      DATE,
    valid_until     DATE,
    is_ai_generated BOOLEAN DEFAULT FALSE,
    notes           TEXT,
    created_at      TIMESTAMPTZ DEFAULT NOW()
);

-- ============================================================
-- EXERCISE PLANS
-- ============================================================

CREATE TABLE exercise_plans (
    id              UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    patient_id      UUID REFERENCES patient_profiles(id),
    created_by      UUID REFERENCES users(id),
    title           VARCHAR(255),
    weekly_sessions INT DEFAULT 3,
    session_duration_min INT DEFAULT 45,
    intensity       VARCHAR(20),                 -- low, moderate, high
    exercises       JSONB NOT NULL,
    valid_from      DATE,
    valid_until     DATE,
    is_ai_generated BOOLEAN DEFAULT FALSE,
    notes           TEXT,
    created_at      TIMESTAMPTZ DEFAULT NOW()
);

-- ============================================================
-- NOTIFICATIONS
-- ============================================================

CREATE TABLE notifications (
    id          UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    user_id     UUID REFERENCES users(id) ON DELETE CASCADE,
    type        notification_type NOT NULL,
    channel     notification_channel NOT NULL,
    title_ar    VARCHAR(500) NOT NULL,
    body_ar     TEXT,
    data        JSONB DEFAULT '{}',              -- deep link, entity IDs
    is_read     BOOLEAN DEFAULT FALSE,
    is_sent     BOOLEAN DEFAULT FALSE,
    sent_at     TIMESTAMPTZ,
    read_at     TIMESTAMPTZ,
    scheduled_at TIMESTAMPTZ DEFAULT NOW(),
    created_at  TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX idx_notifications_user ON notifications(user_id, is_read, created_at DESC);

-- ============================================================
-- COMMUNITY
-- ============================================================

CREATE TABLE community_posts (
    id          UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    author_id   UUID REFERENCES users(id),
    sector      health_sector NOT NULL,
    title       VARCHAR(500),
    body        TEXT NOT NULL,
    is_anonymous BOOLEAN DEFAULT FALSE,
    is_pinned   BOOLEAN DEFAULT FALSE,
    is_approved BOOLEAN DEFAULT FALSE,
    tags        TEXT[] DEFAULT '{}',
    likes_count INT DEFAULT 0,
    replies_count INT DEFAULT 0,
    views_count INT DEFAULT 0,
    created_at  TIMESTAMPTZ DEFAULT NOW(),
    updated_at  TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE community_replies (
    id          UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    post_id     UUID REFERENCES community_posts(id) ON DELETE CASCADE,
    author_id   UUID REFERENCES users(id),
    body        TEXT NOT NULL,
    is_anonymous BOOLEAN DEFAULT FALSE,
    is_approved BOOLEAN DEFAULT FALSE,
    is_doctor_reply BOOLEAN DEFAULT FALSE,
    likes_count INT DEFAULT 0,
    created_at  TIMESTAMPTZ DEFAULT NOW()
);

-- ============================================================
-- CONTENT / EDUCATION
-- ============================================================

CREATE TABLE content_articles (
    id          UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    author_id   UUID REFERENCES users(id),
    sector      health_sector,
    type        content_type DEFAULT 'article',
    title_ar    VARCHAR(500) NOT NULL,
    title_en    VARCHAR(500),
    slug        VARCHAR(500) UNIQUE NOT NULL,
    summary_ar  TEXT,
    body_ar     TEXT NOT NULL,
    body_en     TEXT,
    cover_image TEXT,
    tags        TEXT[] DEFAULT '{}',
    read_time_min INT,
    is_published BOOLEAN DEFAULT FALSE,
    published_at TIMESTAMPTZ,
    views_count INT DEFAULT 0,
    likes_count INT DEFAULT 0,
    seo_title   VARCHAR(255),
    seo_desc    VARCHAR(500),
    created_at  TIMESTAMPTZ DEFAULT NOW(),
    updated_at  TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX idx_articles_sector ON content_articles(sector, is_published, published_at DESC);

-- ============================================================
-- COUPONS & PROMOTIONS
-- ============================================================

CREATE TABLE coupons (
    id              UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    code            VARCHAR(50) UNIQUE NOT NULL,
    description     VARCHAR(255),
    discount_type   VARCHAR(20) NOT NULL,        -- percentage, fixed
    discount_value  DECIMAL(10,2) NOT NULL,
    min_order_value DECIMAL(10,2) DEFAULT 0,
    max_discount    DECIMAL(10,2),
    usage_limit     INT,
    usage_count     INT DEFAULT 0,
    user_limit      INT DEFAULT 1,               -- uses per user
    valid_from      TIMESTAMPTZ DEFAULT NOW(),
    valid_until     TIMESTAMPTZ,
    applicable_to   VARCHAR(50),                 -- all, products, consultations
    is_active       BOOLEAN DEFAULT TRUE,
    created_at      TIMESTAMPTZ DEFAULT NOW()
);

-- ============================================================
-- AUDIT LOG
-- ============================================================

CREATE TABLE audit_logs (
    id          UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    user_id     UUID REFERENCES users(id),
    action      VARCHAR(100) NOT NULL,
    entity_type VARCHAR(100),
    entity_id   UUID,
    old_data    JSONB,
    new_data    JSONB,
    ip_address  INET,
    user_agent  TEXT,
    created_at  TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX idx_audit_user ON audit_logs(user_id, created_at DESC);
CREATE INDEX idx_audit_entity ON audit_logs(entity_type, entity_id);

-- ============================================================
-- TRIGGERS
-- ============================================================

-- Auto update updated_at
CREATE OR REPLACE FUNCTION update_updated_at()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = NOW();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_users_updated_at BEFORE UPDATE ON users
    FOR EACH ROW EXECUTE FUNCTION update_updated_at();
CREATE TRIGGER trg_patient_profiles_updated_at BEFORE UPDATE ON patient_profiles
    FOR EACH ROW EXECUTE FUNCTION update_updated_at();
CREATE TRIGGER trg_consultations_updated_at BEFORE UPDATE ON consultations
    FOR EACH ROW EXECUTE FUNCTION update_updated_at();
CREATE TRIGGER trg_prescriptions_updated_at BEFORE UPDATE ON prescriptions
    FOR EACH ROW EXECUTE FUNCTION update_updated_at();
CREATE TRIGGER trg_products_updated_at BEFORE UPDATE ON products
    FOR EACH ROW EXECUTE FUNCTION update_updated_at();
CREATE TRIGGER trg_orders_updated_at BEFORE UPDATE ON orders
    FOR EACH ROW EXECUTE FUNCTION update_updated_at();
CREATE TRIGGER trg_subscriptions_updated_at BEFORE UPDATE ON subscriptions
    FOR EACH ROW EXECUTE FUNCTION update_updated_at();

-- Update doctor rating after review
CREATE OR REPLACE FUNCTION update_doctor_rating()
RETURNS TRIGGER AS $$
BEGIN
    UPDATE doctor_profiles SET
        rating = (SELECT AVG(rating)::DECIMAL(3,2) FROM consultations
                  WHERE doctor_id = NEW.doctor_id AND rating IS NOT NULL),
        total_reviews = (SELECT COUNT(*) FROM consultations
                         WHERE doctor_id = NEW.doctor_id AND rating IS NOT NULL)
    WHERE id = NEW.doctor_id;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_update_doctor_rating
    AFTER INSERT OR UPDATE OF rating ON consultations
    FOR EACH ROW WHEN (NEW.rating IS NOT NULL)
    EXECUTE FUNCTION update_doctor_rating();

-- Update product rating
CREATE OR REPLACE FUNCTION update_product_rating()
RETURNS TRIGGER AS $$
BEGIN
    UPDATE products SET
        rating = (SELECT AVG(rating)::DECIMAL(3,2) FROM product_reviews
                  WHERE product_id = NEW.product_id AND is_approved = TRUE),
        total_reviews = (SELECT COUNT(*) FROM product_reviews
                         WHERE product_id = NEW.product_id AND is_approved = TRUE)
    WHERE id = NEW.product_id;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_update_product_rating
    AFTER INSERT OR UPDATE ON product_reviews
    FOR EACH ROW EXECUTE FUNCTION update_product_rating();
