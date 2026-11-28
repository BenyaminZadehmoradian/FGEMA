<div dir="rtl">

# نوبت‌دهی memoryهای مشترک: `MC_LayerArbiter`، `MC_LaneJoin` و `MC_Mux`

**در یک جمله:** هسته‌ها memoryهای layer 0 تا 2 را نوبتی استفاده می‌کنند. این سه ماژول تعیین می‌کنند
نوبت کیست، کی نوبت تمام می‌شود، و address کدام هسته به memory برسد.

- فایل اصلی GEMA: ندارد. این سه فایل کد تازه‌ی FGEMA هستند (لایه‌ی مدیریت). در GEMA هر memory فقط یک
  هسته داشت و نوبتی لازم نبود.
- فایل‌های FGEMA: [`rtl/MC_LayerArbiter.v`](../rtl/MC_LayerArbiter.v)،
  [`rtl/MC_LaneJoin.v`](../rtl/MC_LaneJoin.v)، [`rtl/MC_Mux.v`](../rtl/MC_Mux.v)
- تعداد تغییر: صفر. کد تازه است و علامت `MCGEMA CHANGE` ندارد. به سبک کدنویسی GEMA نوشته شده است.
- اول فصل [LISA.v](LISA.md) را بخوانید، به‌خصوص «ورودی‌های صبر (stall)» و «خروجی‌های خبر (handshake)».

## ۱. مسئله چیست؟

در FGEMA، memoryهای layer 0، 1 و 2 فقط **یک نسخه** دارند. همه‌ی هسته‌ها از همان یک نسخه می‌خوانند.
توضیح سرِ `MC_Top.v` دلیلش را می‌گوید: یک نسخه‌ی جدا برای هر هسته، در سه هسته، 49% تراشه را می‌گرفت.

هر memory دو port دارد:

- port `A` برای مسیر L (کران پایین)
- port `B` برای مسیر H (کران بالا)

یک هسته هر دو مسیر را **هم‌زمان** می‌رود. پس هر دو port را با هم لازم دارد. در نتیجه در هر لحظه فقط
**یک** هسته می‌تواند صاحب یک layer باشد.

چرا هسته‌ی دیگر فقط «کنار گذاشته» نمی‌شود و باید **صبر** کند؟ چون state machine هسته روی تأخیر ثابت
خواندن از memory حساب می‌کند. اگر هسته‌ای port را نگیرد و ادامه دهد، بی‌صدا کلمه‌ی صاحب layer را
می‌خواند. پس در `Interrupt_Lk` صبر می‌کند تا صاحب layer شود.

layer 3 مشترک نیست. هر هسته layer 3 خودش را دارد و DRAM را از طریق `MC_Port` می‌بیند. پس layer 3
arbiter ندارد.

## ۲. تصویر کلی: سه قطعه برای هر layer

برای هر کدام از layer 0، 1 و 2، `MC_Top` این‌ها را می‌سازد:

1. یک `MC_LaneJoin`: «هر دو مسیر L و H این layer را تمام کردند.»
2. یک `MC_LayerArbiter`: صف هسته‌ها. اولیِ صف صاحب layer است (`Owner`)؛ بقیه صبر می‌کنند (`Stall`).
3. هشت `MC_Mux`: address و enable صاحب layer را به memory می‌رسانند.

جواب memory (مثلاً `ArrayData_L_L0`) به **همه‌ی** هسته‌ها وصل است. فقط صاحب layer از آن استفاده می‌کند،
چون بقیه در حال صبر هستند.

![share](fig/MC_Arbiter/fig_share.svg)

مثل یک دستگاه کپی در اداره: یک دستگاه برای همه. یک صف جلوی آن هست. نفر اول کار می‌کند. بقیه منتظرند.
وقتی نفر اول **هر دو** کارش (رو و پشت برگه) تمام شد، دستگاه را به نفر بعدی می‌دهد.

## ۳. `MC_LayerArbiter`: صف نوبت

### ۳-۱. چه کار می‌کند؟

- هسته‌ها به **ترتیب رسیدن** در صف می‌ایستند.
- اولیِ صف (head) صاحب layer است.
- بقیه‌ی هسته‌های صف `Stall = 1` می‌گیرند.
- صاحب فقط وقتی عوض می‌شود که صاحب فعلی layer را **پس بدهد** (`Release`).

چون ترتیب همان ترتیب رسیدن است، هیچ هسته‌ای به خاطر یک همسایه‌ی پرکار برای همیشه گرسنه نمی‌ماند.

`Request` و `Release` پالس‌های یک‌کلاکی هستند.

### ۳-۲. parameterها و portها

- `N`: تعداد هسته (پیش‌فرض 3؛ `MC_Top` می‌دهد `NC`).
- `Request`: پالس «این layer را می‌خواهم»، یک bit برای هر هسته.
- `Release`: پالس «این layer را پس دادم».
- `Owner`: one-hot؛ کدام هسته صاحب است.
- `Stall`: کدام هسته‌ها در صف هستند ولی اول صف نیستند.
- `Busy`: صف خالی نیست. (`MC_Top` به آن وصل نیست.)

### ۳-۳. داخلش چیست؟

خود arbiter فقط یک `MC_Queue` است و سه سیم:

- `Owner = Head`
- `Stall = Waiting`
- `Busy = ~Empty`

`MC_Queue` (فصل جداگانه دارد) برای هر هسته یک «جای در صف» (`Position`) نگه می‌دارد. جای 1 یعنی head. جای 0
یعنی «در صف نیست».

</div>

<details>
<summary dir="rtl">کد دقیق MC_LayerArbiter (خط 28 تا 57 در MC_LayerArbiter.v)</summary>

```verilog
module MC_LayerArbiter
	#(parameter N = 3)
	 (input              Clk,
	  input              Reset,
	  input      [N-1:0] Request,
	  input      [N-1:0] Release,
	  output     [N-1:0] Owner,
	  output     [N-1:0] Stall,
	  output             Busy
    );

wire         Empty;
wire [N-1:0] Head;
wire [N-1:0] Waiting;

MC_Queue #(.N(N)) Order
	(.Clk(Clk),
	 .Reset(Reset),
	 .Enqueue(Request),
	 .Dequeue(Release),
	 .Head(Head),
	 .Waiting(Waiting),
	 .Position(),
	 .Empty(Empty));

assign Owner = Head;
assign Stall = Waiting;
assign Busy  = ~Empty;

endmodule
```

</details>

<div dir="rtl">

### ۳-۴. سه قاعده‌ی `MC_Queue` که اینجا مهم‌اند

از کد و توضیح سرِ `MC_Queue.v`:

1. اگر دو هسته در **یک کلاک** درخواست بدهند، هسته‌ی با شماره‌ی کمتر جلوتر می‌ایستد.
2. هسته‌ای که الان در صف است، دوباره وارد نمی‌شود.
3. `Release` از هسته‌ای که در صف نیست، اثری ندارد (`Leaving = Dequeue & Queued`).

قاعده‌ی 3 لازم است، چون `MC_Top` با `Finish` هسته هم `Release` می‌فرستد، حتی اگر آن هسته صاحب هیچ layerی نباشد.

### ۳-۵. یک مثال قدم‌به‌قدم

چهار هسته و layer 0. اول layer آزاد است.

![queue](fig/MC_Arbiter/fig_queue.svg)

1. کلاک 1: هسته‌ی 2 `Request` می‌دهد. صف: [2]. `Owner = 0100`.
2. کلاک 3: هسته‌ی 0 `Request` می‌دهد. صف: [2، 0]. `Stall[0] = 1`.
3. کلاک 4: هسته‌ی 3 `Request` می‌دهد. صف: [2، 0، 3]. `Stall[3] = 1`.
4. کلاک 9: هسته‌ی 2 `Release` می‌دهد. صف: [0، 3]. حالا `Owner = 0001` و هسته‌ی 0 ادامه می‌دهد.
5. هسته‌ی 3 هنوز صبر می‌کند تا هسته‌ی 0 هم `Release` بدهد.

### ۳-۶. زمان‌بندی با state machine هسته

مثلاً در `Layer1`:

- state `001`: هسته `ip_start_L1` را می‌فرستد. این همان `Request` است.
- لبه‌ی کلاک: صف به‌روز می‌شود و هسته به state `010` می‌رود.
- state `010`: هسته به `Interrupt_L1` نگاه می‌کند. حالا صف درخواستش را دارد. اگر `1` باشد، در `010` می‌ماند.

### ۳-۷. اتصال در `MC_Top`

- `Request = ip_start_Lk_v`
- `Release = LaneRelease_Lk | Finish_v`
- `Owner` به `MC_Mux`ها می‌رود (`Owner_Lk`).
- `Stall` می‌شود `Interrupt_Lk_v` و به هسته‌ها برمی‌گردد.

چرا `Finish_v` هم `Release` است؟ توضیح `MC_Top` می‌گوید: مسیری که با range violation از layer بیرون
می‌رود، `ip_end` نمی‌فرستد. بدون `Finish`، آن layer هیچ‌وقت آزاد نمی‌شد.

</div>

<details>
<summary dir="rtl">کد دقیق اتصال layer 0 (خط 655 تا 681 در MC_Top.v)</summary>

```verilog
// Layers 0..2 are shared. Both lanes must end a layer before it is free; they end
// on different clocks, so the pair is joined before the arbiter sees a release.
// WORK-RELFIN-01: a core's Finish also releases any layer it still holds (a lane
// that leaves a layer through a range violation sends no ip_end); the arbiter
// ignores a release from a core that holds nothing.
MC_LaneJoin
	#(.N (NC))
	  Join_L0
	 (.Clk   (Clk),
	  .Reset (Reset),
	  .Clear (ip_start_L0_v),
	  .End_L (ip_end_L_L0_v),
	  .End_H (ip_end_H_L0_v),
	  .Both  (LaneRelease_L0)
    );

MC_LayerArbiter
	#(.N (NC))
	  Arbiter_L0
	 (.Clk     (Clk),
	  .Reset   (Reset),
	  .Request (ip_start_L0_v),
	  .Release (LaneRelease_L0 | Finish_v),
	  .Owner   (Owner_L0),
	  .Stall   (Interrupt_L0_v),
	  .Busy    ()
    );
```

</details>

<div dir="rtl">

layer 1 و layer 2 دقیقاً همین را دارند، با `_L1` و `_L2`.

## ۴. `MC_LaneJoin`: هر دو مسیر تمام شد؟

### ۴-۱. چه کار می‌کند؟

هسته یک layer را با دو مسیر می‌رود: L و H. این دو با هم تمام نمی‌شوند. `End_L` و `End_H` دو پالس تک
هستند، روی **کلاک‌های مختلف**.

layer فقط وقتی آزاد است که **هر دو** تمام شده باشند. `MC_LaneJoin` این را تشخیص می‌دهد و یک پالس
یک‌کلاکی می‌دهد: `Both`. arbiter همین را به‌عنوان `Release` می‌گیرد.

### ۴-۲. چرا مهم است؟

توضیح سرِ فایل دو خطا را می‌گوید:

- اگر روی **اولین** مسیر آزاد شود: هسته‌ی بعدی وارد می‌شود، در حالی که این هسته هنوز می‌خواند. دو هسته در
  layerی که فقط یکی را جواب می‌دهد.
- اگر روی **هیچ‌کدام** آزاد نشود: layer برای همیشه گرفته می‌ماند.

هر دو خطا بی‌صدا هستند، چون memory به هر کسی که بپرسد جواب می‌دهد.

### ۴-۳. portها

- `N`: تعداد هسته.
- `Clear`: هسته دارد وارد layer می‌شود. پایان‌های قدیمی فراموش می‌شوند. در `MC_Top` همان `ip_start_Lk_v` است.
- `End_L` و `End_H`: پالس پایان هر مسیر. در `MC_Top`: `ip_end_L_Lk_v` و `ip_end_H_Lk_v`.
- `Both`: پالس «هر دو تمام شد».

### ۴-۴. بلوک `generate` (اسمش `Lanes`)

برای هر هسته:

- `Seen_L` و `Seen_H`: register. یادشان می‌ماند که یک مسیر **قبلاً** تمام شده است.
- `Have_L = Seen_L | End_L`: مسیر L یا قبلاً تمام شده یا همین الان تمام می‌شود.
- `Done = Have_L & Have_H`: هر دو در دست است.
- `Both = Done & (End_L | End_H)`: فقط روی کلاکی که جفت را **کامل** می‌کند.

دو `always` (یکی برای `Seen_L`، یکی برای `Seen_H`):

1. با `Clear` یا `Done` صفر می‌شوند.
2. وگرنه، با پالس پایان مسیر خودشان `1` می‌شوند.

</div>

<details>
<summary dir="rtl">کد دقیق MC_LaneJoin (خط 32 تا 87 در MC_LaneJoin.v)</summary>

```verilog
module MC_LaneJoin
	#(parameter N = 3)
	 (input              Clk,
	  input              Reset,
	  input      [N-1:0] Clear,
	  input      [N-1:0] End_L,
	  input      [N-1:0] End_H,
	  output     [N-1:0] Both
    );

genvar gi;

generate
	for (gi = 0; gi < N; gi = gi + 1) begin : Lanes
		reg  Seen_L;
		reg  Seen_H;
		wire Have_L;
		wire Have_H;
		wire Done;

		// both lanes are in once this pulse completes what was already seen
		assign Have_L   = Seen_L | End_L[gi];
		assign Have_H   = Seen_H | End_H[gi];
		assign Done     = Have_L & Have_H;
		// one clock wide: only on the edge that completes the pair
		assign Both[gi] = Done & (End_L[gi] | End_H[gi]);

		always @ (posedge Clk, posedge Reset) begin

		if(Reset)
			Seen_L <= 1'b0;
		else if(Clear[gi] | Done)
			Seen_L <= 1'b0;
		else if(End_L[gi])
			Seen_L <= 1'b1;
		else
			Seen_L <= Seen_L;

		end

		always @ (posedge Clk, posedge Reset) begin

		if(Reset)
			Seen_H <= 1'b0;
		else if(Clear[gi] | Done)
			Seen_H <= 1'b0;
		else if(End_H[gi])
			Seen_H <= 1'b1;
		else
			Seen_H <= Seen_H;

		end
	end
endgenerate

endmodule
```

</details>

<div dir="rtl">

### ۴-۵. مثال

![lanejoin](fig/MC_Arbiter/fig_lanejoin.svg)

1. کلاک 5: `End_L = 1`. `Have_L = 1`، ولی `Have_H = 0`. پس `Both = 0`. `Seen_L` می‌شود `1`.
2. کلاک 6 و 7: خبری نیست. `Seen_L` هنوز `1` است.
3. کلاک 8: `End_H = 1`. `Have_L = 1` (از `Seen_L`) و `Have_H = 1`. پس `Done = 1` و `Both = 1`.
4. لبه‌ی بعد: `Seen_L` و `Seen_H` صفر می‌شوند. آماده برای دفعه‌ی بعد.

اگر هر دو در یک کلاک تمام شوند، `Both` همان کلاک `1` می‌شود.

## ۵. `MC_Mux`: کلمه‌ی صاحب layer به memory برسد

### ۵-۱. چه کار می‌کند؟

یک multiplexer از N به 1، برای کلمه‌های W bit. `Select` one-hot است.

- کلمه‌ی هسته‌ای که `Select` آن `1` است، به خروجی می‌رود.
- اگر هیچ bitی `1` نباشد (کسی صاحب نیست)، خروجی `0` است.

### ۵-۲. چطور؟ (شکل AND-OR)

1. هر کلمه با bit انتخاب خودش AND می‌شود (`Masked`). کلمه‌ی بقیه صفر می‌شود.
2. همه‌ی کلمه‌های mask‌شده با هم OR می‌شوند (`OrChain`).

پس هیچ هسته‌ای «پیش‌فرض» نیست و اولویتی هم وجود ندارد. اگر بیش از یک bit `1` باشد، خروجی OR آن
کلمه‌هاست. arbiterهایی که `Select` را می‌سازند، هرگز این کار را نمی‌کنند.

مثال با `N = 4` و `W = 4`:

| هسته | `DataIn` | `Select` | `Masked` |
|---|---|---|---|
| 0 | `0101` | 0 | `0000` |
| 1 | `0011` | 0 | `0000` |
| 2 | `1110` | 1 | `1110` |
| 3 | `1000` | 0 | `0000` |

`DataOut` = OR ستون آخر = `1110`، یعنی کلمه‌ی هسته‌ی 2.

### ۵-۳. parameterها و portها

- `N`: تعداد ورودی (پیش‌فرض 3).
- `W`: عرض هر کلمه (پیش‌فرض 8).
- `Select`: N bit، one-hot.
- `DataIn`: N کلمه پشت سر هم. کلمه‌ی هسته‌ی i در bitهای `i*W` تا `i*W+W-1`.
- `DataOut`: یک کلمه.

### ۵-۴. بلوک `generate` (اسمش `Words`)

برای هر کلمه:

- `Masked` آن کلمه ساخته می‌شود.
- اگر کلمه‌ی اول است (`First`)، `OrChain` همان `Masked` است.
- وگرنه (`Next`)، `OrChain` = `OrChain` قبلی OR `Masked` فعلی.

آخرین تکه‌ی `OrChain` خروجی است. این ماژول clock ندارد؛ کاملاً ترکیبی است.

</div>

<details>
<summary dir="rtl">کد دقیق MC_Mux (خط 27 تا 53 در MC_Mux.v)</summary>

```verilog
module MC_Mux
	#(parameter N = 3,
	  parameter W = 8)
	 (input      [N-1:0]   Select,
	  input      [N*W-1:0] DataIn,
	  output     [W-1:0]   DataOut
    );

wire [N*W-1:0] Masked;
wire [N*W-1:0] OrChain;

genvar gi;
generate
	for (gi = 0; gi < N; gi = gi + 1) begin : Words
		assign Masked[gi*W +: W] = DataIn[gi*W +: W] & {W{Select[gi]}};
		if (gi == 0) begin : First
			assign OrChain[gi*W +: W] = Masked[gi*W +: W];
		end
		else begin : Next
			assign OrChain[gi*W +: W] = OrChain[(gi-1)*W +: W] | Masked[gi*W +: W];
		end
	end
endgenerate

assign DataOut = OrChain[(N-1)*W +: W];

endmodule
```

</details>

<div dir="rtl">

### ۵-۵. اتصال در `MC_Top`

برای هر layer مشترک، هشت `MC_Mux` با `Select = Owner_Lk` هست. روی هم 24 تا:

| سیگنال (مسیر L و H) | عرض `W` |
|---|---|
| `ArrayAddress_L/H` | `AIW_Lk` |
| `NextMB_Index_L/H` | `AIW_Lk` |
| `MemReadEn_L/H` | 1 |
| `ReadNextMB_L/H` | 1 |

نکته: `MemReadEn` و `ReadNextMB` هم از mux رد می‌شوند. پس enable هسته‌ای که صبر می‌کند، به memory نمی‌رسد.

</div>

<details>
<summary dir="rtl">کد دقیق یکی از muxها (خط 729 تا 737 در MC_Top.v)</summary>

```verilog
// the owning core's word reaches the layer memory; nobody owning drives zero
MC_Mux
	#(.N (NC),
	  .W (AIW_L0))
	  Mux_ArrayAddress_L_L0
	 (.Select  (Owner_L0),
	  .DataIn  (ArrayAddress_L_L0_v),
	  .DataOut (ArrayAddress_L_L0)
    );
```

</details>

<div dir="rtl">

خروجی mux به memory مشترک می‌رود. مثلاً memory داده‌ی layer 0:

</div>

<details>
<summary dir="rtl">کد دقیق (خط 946 تا 958 در MC_Top.v)</summary>

```verilog
// The shared layer memories: one copy each, whatever NC is. Dual port: A carries
// the low lane, B the high lane, because ONE core walks both at once.
Layer0_DataStructure
	  L0_DS
	 (.clka  (Clk),
	  .ena   (MemReadEn_L_L0),
	  .addra (ArrayAddress_L_L0),
	  .douta (ArrayData_L_L0),
	  .clkb  (Clk),
	  .enb   (MemReadEn_H_L0),
	  .addrb (ArrayAddress_H_L0),
	  .doutb (ArrayData_H_L0)
    );
```

</details>

<div dir="rtl">

`MC_Mux` جای دیگری هم به کار رفته است: داخل `MC_Port` (مثلاً `GrantReqAddressMux` با `Select = Grant`).
آن در فصل `MC_Port` می‌آید.

## ۶. جمع‌بندی: یک دور کامل

1. هسته در state `001` یک layer، `ip_start_Lk` می‌فرستد.
2. `MC_LayerArbiter` آن را در صف می‌گذارد. `MC_LaneJoin` پایان‌های قدیمی را پاک می‌کند (`Clear`).
3. اگر هسته اول صف نیست، `Interrupt_Lk = 1` و در state `010` صبر می‌کند.
4. وقتی اول صف شد، `Owner` به آن اشاره می‌کند و `MC_Mux`ها address آن را به memory می‌رسانند.
5. مسیر L و مسیر H هر کدام `ip_end` می‌فرستند. `MC_LaneJoin` روی دومی `Both` می‌دهد.
6. arbiter هسته را از صف بیرون می‌برد. نفر بعدی صاحب layer می‌شود.

با این نوبت‌دهی، در `NC = 4`، طول read `L = 1024` و 500 read، جواب هر 500 read با جواب GEMA یکی است
(500/500) و کل کار 49,556 کلاک طول می‌کشد.

فصل قبل: [MC_Feed.md](MC_Feed.md)، رساندن readها به هسته‌ها.

</div>
