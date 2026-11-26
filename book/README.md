<div dir="rtl">

# کتاب FGEMA

برای هر فایل کد در این repo یک فصل جدا. هر فصل:

- به فارسی است و اصطلاحات فنی انگلیسی مانده‌اند؛
- برای کسی نوشته شده که دانش قبلی ندارد، با مثال و شکل؛
- کد دقیق هر بخش را در یک قسمت تاشو («کد دقیق») آورده است؛
- برای خواندن روی گوشی هم مناسب است.

## نقشه‌ی راه: به این ترتیب بخوانید

هر مرحله روی مرحله‌ی قبل ساخته می‌شود. فصل‌هایی که هنوز نوشته نشده‌اند، با «(به‌زودی)» مشخص شده‌اند.

**مرحله‌ی ۱: تصویر کلی و اصطلاح‌ها** (حتماً اول این را بخوانید)

1. [LISA.v](LISA.md): GEMA چیست، layer چیست، `M` و `B`، memory مشترک، صبر (stall) و خبر (handshake).
   همه‌ی فصل‌های بعدی از این اصطلاح‌ها استفاده می‌کنند.

**مرحله‌ی ۲: داخل یک هسته، از بالا به پایین**

2. [LISA_Datapath.v](LISA_Datapath.md): چهار layer کنار هم، و سیم‌هایی که به آن‌ها می‌رسد.
3. [Layer0.v](Layer0.md): اولین layer. state machine و صبر برای اولین بار با تفصیل.
4. [Layer1.v](Layer1.md): مثل Layer0، به‌اضافه‌ی `Pip1` (شروع پشت سر هم هسته‌ها).
5. Layer2.v (به‌زودی)
6. Layer3.v (به‌زودی): layer آخر، که داده‌اش را از DRAM می‌آورد.

**مرحله‌ی ۳: بخش‌های ریزتر یک layer**

7. PredictionCorrection.v (به‌زودی): واحد اصلاح حدس.
8. PredictionCorrection_L3.v (به‌زودی)
9. MemRangeDetrmination.v و MemRangeDetermination_L3.v (به‌زودی)

**مرحله‌ی ۴: مدیریت یک read و prefetching**

10. ReadChunkHandling.v (به‌زودی): مدیر یک read.
11. Prediction.v (به‌زودی): مرحله‌ی prefetching.

**مرحله‌ی ۵: فایل‌های GEMA که تغییر نکرده‌اند**

12. LISA_Controller.v، PredictionBlock.v، MemoryController.v و RightMost.v (به‌زودی)

**مرحله‌ی ۶: لایه‌ی مدیریت FGEMA (چند هسته با هم)**

13. mc_top.v (به‌زودی): نقشه‌ی کل.
14. mc_buffer.v، mc_sched.v و mc_start.v (به‌زودی): رساندن readها به هسته‌ها و شروع پشت سر هم.
15. mc_layer_arb.v، mc_lane_join.v و mc_mux.v (به‌زودی): نوبت‌دهی memoryهای مشترک.
16. mc_port.v و mc_portpool.v (به‌زودی): اشتراک DRAM.
17. mc_queue.v و mc_result.v (به‌زودی): جمع کردن جواب‌ها.

**مرحله‌ی ۷: ساخت روی FPGA و آزمایش**

18. mc_pins.v و اسکریپت‌های build (به‌زودی)
19. testbench و اسکریپت‌های simulation (به‌زودی)

</div>
