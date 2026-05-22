# منصة الصحة الرقمية — دليل المطور الكامل

## نظرة عامة على المشروع

منصة صحة رقمية D2C متكاملة مبنية بأحدث التقنيات، تغطي ثلاثة قطاعات:
- **إدارة الوزن** — GLP-1، تغذية، تمارين، متابعة ذكية
- **العناية بالشعر** — تشخيص AI، وصفات طبية، منتجات مخصصة
- **صحة الرجل** — بيئة سرية، استشارات متخصصة، علاجات شاملة

---

## هيكل الملفات

```
healthplatform/
├── backend/                     # FastAPI + Python
│   ├── main.py                  # نقطة دخول التطبيق
│   ├── requirements.txt
│   ├── Dockerfile
│   └── app/
│       ├── core/
│       │   ├── config.py        # إعدادات التطبيق
│       │   ├── database.py      # اتصال PostgreSQL + Redis
│       │   └── security.py      # JWT + Auth
│       ├── api/v1/
│       │   ├── auth.py          # تسجيل، دخول، OTP
│       │   ├── consultations.py # الاستشارات الطبية
│       │   ├── products.py      # المنتجات والصيدلية
│       │   ├── orders.py        # الطلبات والتوصيل
│       │   ├── payments.py      # Moyasar الدفع
│       │   ├── subscriptions.py # الاشتراكات
│       │   ├── prescriptions.py # الوصفات الطبية
│       │   ├── ai_engine.py     # الذكاء الاصطناعي
│       │   ├── notifications.py # الإشعارات
│       │   ├── community.py     # المجتمع والمنتديات
│       │   └── content.py       # المقالات والمحتوى
│       ├── models/              # SQLAlchemy Models
│       └── services/
│           ├── ai_service.py    # Claude + OpenAI
│           ├── sms.py           # Twilio SMS
│           ├── video.py         # Agora Video
│           ├── storage.py       # AWS S3
│           └── notifications.py # FCM Push
│
├── frontend/                    # Next.js 14 + TypeScript
│   ├── app/
│   │   ├── layout.tsx
│   │   ├── (auth)/              # صفحات المصادقة
│   │   │   ├── login/
│   │   │   ├── register/
│   │   │   └── verify/
│   │   └── (dashboard)/         # الواجهة الرئيسية
│   │       ├── dashboard/
│   │       ├── dashboard/weight/
│   │       ├── dashboard/hair/
│   │       ├── dashboard/mens-health/
│   │       ├── dashboard/consultations/
│   │       ├── dashboard/shop/
│   │       ├── dashboard/community/
│   │       └── dashboard/profile/
│   ├── components/
│   │   ├── ui/                  # Button, Card, Input, Modal...
│   │   ├── consultation/        # BookingFlow, VideoCall
│   │   ├── ai/                  # HealthAssessment, Results
│   │   ├── shop/                # ProductCard, Cart
│   │   └── community/           # Posts, Replies
│   ├── hooks/                   # React Query hooks
│   ├── store/                   # Zustand stores
│   ├── lib/                     # api.ts, utils.ts
│   └── types/                   # TypeScript types
│
├── database/
│   └── schema.sql               # مخطط PostgreSQL الكامل
│
└── deployment/
    ├── docker-compose.yml
    └── nginx/nginx.conf
```

---

## التقنيات المستخدمة

### Backend
| التقنية | الاستخدام |
|---------|-----------|
| FastAPI | إطار العمل الرئيسي |
| PostgreSQL 15 | قاعدة البيانات |
| Redis 7 | Cache + Sessions + Queue |
| SQLAlchemy 2.0 (Async) | ORM |
| JWT + bcrypt | المصادقة والأمان |
| Anthropic Claude | AI تحليل + توصيات |
| Twilio | SMS و OTP |
| Agora | مكالمات الفيديو |
| AWS S3 (Bahrain) | تخزين الملفات |
| Moyasar | بوابة الدفع السعودية |
| Firebase FCM | إشعارات Push |
| Celery + Redis | المهام الخلفية |

### Frontend
| التقنية | الاستخدام |
|---------|-----------|
| Next.js 14 (App Router) | إطار React |
| TypeScript | Type safety |
| TailwindCSS | Styling |
| Framer Motion | Animations |
| React Query v5 | Server state |
| Zustand | Client state |
| React Hook Form + Zod | Forms + Validation |
| Recharts | الرسوم البيانية |
| Agora RTC | Video SDK |

---

## تشغيل المشروع محلياً

### المتطلبات
- Docker Desktop
- Node.js 20+
- Python 3.12+

### خطوات الإعداد

```bash
# 1. استنساخ المشروع
git clone https://github.com/yourorg/health-platform
cd health-platform

# 2. إعداد متغيرات البيئة
cp .env.example .env
# افتح .env وأضف مفاتيحك

# 3. تشغيل كل شيء بأمر واحد
docker compose up -d

# 4. التحقق من الخدمات
docker compose ps

# 5. تشغيل migrations
docker compose exec api alembic upgrade head

# 6. إضافة بيانات تجريبية
docker compose exec api python -m app.scripts.seed_data
```

### الروابط المحلية
- **Frontend:** http://localhost:3000
- **API Docs:** http://localhost:8000/docs
- **API ReDoc:** http://localhost:8000/redoc

---

## نقاط API الرئيسية

### المصادقة
```
POST /api/v1/auth/register         تسجيل مستخدم
POST /api/v1/auth/login            تسجيل دخول
POST /api/v1/auth/verify-otp       تحقق OTP
POST /api/v1/auth/send-otp         إرسال OTP
POST /api/v1/auth/refresh          تجديد التوكن
POST /api/v1/auth/logout           خروج
```

### الاستشارات
```
POST /api/v1/consultations/        حجز استشارة
GET  /api/v1/consultations/my      استشاراتي
GET  /api/v1/consultations/{id}    تفاصيل
PATCH /api/v1/consultations/{id}   تحديث (طبيب)
POST /api/v1/consultations/{id}/rate تقييم
```

### الذكاء الاصطناعي
```
POST /api/v1/ai/assess/weight      تقييم الوزن
POST /api/v1/ai/assess/hair        تقييم الشعر
POST /api/v1/ai/assess/mens-health تقييم صحة الرجل
POST /api/v1/ai/analyze-hair-photo تحليل صورة الشعر
GET  /api/v1/ai/recommendations    توصيات مخصصة
```

### المتجر والطلبات
```
GET  /api/v1/products/             قائمة المنتجات
GET  /api/v1/products/{id}         تفاصيل منتج
POST /api/v1/orders/               إنشاء طلب
GET  /api/v1/orders/my             طلباتي
POST /api/v1/payments/initiate     بدء دفع
POST /api/v1/payments/callback/moyasar  webhook
```

### الاشتراكات
```
GET  /api/v1/subscriptions/plans   الخطط المتاحة
POST /api/v1/subscriptions/        اشتراك جديد
GET  /api/v1/subscriptions/my      اشتراكي الحالي
PATCH /api/v1/subscriptions/my/cancel إلغاء
```

---

## الأمان والامتثال

### معايير الأمان المطبقة
- **تشفير البيانات:** AES-256 في S3، TLS 1.3 في النقل
- **المصادقة:** JWT + Refresh Tokens + OTP
- **Rate Limiting:** حماية من Brute Force
- **CORS:** Domain whitelist فقط
- **Security Headers:** HSTS, CSP, X-Frame-Options
- **SQL Injection:** ORM يمنعها تلقائياً
- **Audit Logs:** تسجيل كل العمليات الحساسة

### الامتثال
- **PDPL:** حماية البيانات الشخصية السعودية
- **استضافة:** AWS Bahrain (me-south-1) — داخل المنطقة
- **HIPAA-equivalent:** معايير أمان البيانات الصحية

---

## خارطة طريق التطوير

### ✅ المرحلة 1 — الأساس (جاهز)
- [x] قاعدة البيانات الكاملة
- [x] نظام المصادقة + OTP
- [x] API الاستشارات
- [x] تكامل Claude AI
- [x] إدارة المنتجات والطلبات
- [x] بوابة دفع Moyasar
- [x] نظام الاشتراكات
- [x] الإشعارات + Push

### 🔄 المرحلة 2 — MVP (التالي)
- [ ] لوحة تحكم الأطباء كاملة
- [ ] تكامل Agora للفيديو
- [ ] تطبيق React Native
- [ ] نظام الوصفات PDF
- [ ] لوحة إدارة Admin

### 🔮 المرحلة 3 — النمو
- [ ] AI تحليل صور متقدم (Fine-tuned)
- [ ] تكامل أجهزة Wearable
- [ ] Gamification كامل
- [ ] B2B شراكات التأمين
- [ ] تطبيق جوال نيتف

---

## الدعم والمساهمة

للأسئلة التقنية أو الإضافات، تواصل مع فريق التطوير.

> **ملاحظة:** هذا المشروع مخصص للمملكة العربية السعودية.
> تأكد من الحصول على التراخيص اللازمة من MOH وSFDA قبل الإطلاق.
