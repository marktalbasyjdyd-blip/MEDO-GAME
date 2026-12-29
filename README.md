# MEDO

تطبيق دردشة خفيف باللغة العربية.

## التشغيل محليًا

- `npm install`
- `npm run dev`

## النشر على Cloudflare Pages

- Framework preset: Vite
- Build command: `npm run build`
- Build output directory: `dist`

الواجهة تستخدم Supabase للمصادقة وقاعدة البيانات. خدمة تسجيل الدخول ذات الرقم السري موجودة في Edge Function باسم `medo-auth`.
