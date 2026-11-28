<div dir="rtl">

# `MC_Queue.v` و `MC_Result.v`: جمع کردن جواب‌ها

**در یک جمله:** هسته‌ها کارشان را به ترتیب دلخواه تمام می‌کنند. `MC_Result` جواب هر هسته را نگه می‌دارد
و جواب‌ها را **به همان ترتیبی که هسته‌ها تمام کردند** یکی‌یکی بیرون می‌دهد. صف داخل آن `MC_Queue` است.

- فایل اصلی GEMA: ندارد. این دو فایل کد تازه‌ی FGEMA هستند (لایه‌ی مدیریت). در GEMA فقط یک هسته بود و
  ترتیب جواب‌ها مسئله‌ای نبود.
- فایل‌های FGEMA: [rtl/MC_Queue.v](../rtl/MC_Queue.v) (۱۳۸ خط) و [rtl/MC_Result.v](../rtl/MC_Result.v)
  (۱۱۱ خط)
- تعداد تغییر: علامت `MCGEMA CHANGE` ندارند، چون کل فایل تازه است. به همان سبک کد GEMA نوشته شده‌اند.
- `MC_Queue` دو جا به کار رفته: داخل هر `MC_LayerArbiter` (چه کسی صاحب یک layer مشترک است) و داخل
  `MC_Result` (ترتیب جواب‌ها). طبق توضیح فایل، port های memory **از** آن استفاده نمی‌کنند.

## ۱. مسئله چیست؟

چهار هسته read ها را موازی پردازش می‌کنند. یک read کوتاه زود تمام می‌شود و یک read دیگر دیر. پس هسته‌ی 2
ممکن است قبل از هسته‌ی 0 تمام کند.

بیرون از تراشه فقط **یک** خروجی جواب هست (`ResultValid`، `ResultReady` و داده‌ها). اگر دو هسته در یک کلاک
تمام کنند، هر دو جواب باید جایی صبر کنند.

مثل صف نانوایی: هر کس زودتر رسید، زودتر نانش را می‌گیرد. شماره‌ی هر نفر در صف «جایگاه» (position) اوست.

![order](fig/MC_Result/fig_order.svg)

## ۲. `MC_Queue`: صفی با یک جا برای هر هسته

### ۲-۱. portها و parameterها

| port | جهت | یعنی چه |
|---|---|---|
| `Enqueue[i]` | ورودی | پالس یک‌کلاکی: هسته‌ی `i` وارد صف شود |
| `Dequeue[i]` | ورودی | پالس یک‌کلاکی: هسته‌ی `i` از صف خارج شود |
| `Head` | خروجی | one-hot: هسته‌ای که جایگاهش 1 است (اول صف) |
| `Waiting` | خروجی | در صف هست ولی اول صف نیست |
| `Position` | خروجی (register) | جایگاه هر هسته. `0` یعنی در صف نیست |
| `Empty` | خروجی | صف خالی است |

- `N = 3`: تعداد هسته‌ها.
- `PW`: پهنای هر جایگاه. از `N` حساب می‌شود و هرگز از بیرون داده نمی‌شود. مثلاً `N = 4` → `PW = 3`.

چرا `Enqueue` و `Dequeue` باید **پالس** باشند؟ اگر یک کلاک بیشتر `1` بمانند، صف در هر کلاک دوباره جلو
می‌رود.

</div>

<details>
<summary dir="rtl">کد دقیق portها (خط 46 تا 57 در MC_Queue.v)</summary>

```verilog
module MC_Queue
	#(parameter N  = 3,
	  parameter PW = (N < 2) ? 1 : (N < 4) ? 2 : (N < 8) ? 3 : (N < 16) ? 4 : 5)
	 (input                 Clk,
	  input                 Reset,
	  input      [N-1:0]    Enqueue,
	  input      [N-1:0]    Dequeue,
	  output     [N-1:0]    Head,
	  output     [N-1:0]    Waiting,
	  output reg [N*PW-1:0] Position,
	  output                Empty
    );
```

</details>

<div dir="rtl">

### ۲-۲. قانون اصلی صف

طبق توضیح فایل: جایگاه‌های غیرصفر **دقیقاً** `1` تا `k` هستند و هر کدام مال یک هسته، که `k` تعداد
هسته‌های داخل صف است. برای حفظ این قانون:

1. هر هسته از **جایگاه خودش** خارج می‌شود و فقط هسته‌های **پشت سرش** یک جا جلو می‌آیند.
2. هسته‌ای که در صف هست، دوباره وارد نمی‌شود (وگرنه دو جا می‌گرفت و یکی هرگز پر نمی‌شد).
3. اول خروج‌ها حساب می‌شوند، بعد ورودها. پس یک هسته می‌تواند در یک کلاک خارج شود و به ته صف برگردد.

![queue](fig/MC_Result/fig_queue.svg)

### ۲-۳. چه کسی می‌رود، چه کسی می‌آید؟

- `Queued[i]`: جایگاه هسته‌ی `i` صفر نیست.
- `Head[i]`: جایگاه هسته‌ی `i` برابر `1` است.

</div>

<details>
<summary dir="rtl">کد دقیق سیم‌ها و Queued و Head (خط 59 تا 78 در MC_Queue.v)</summary>

```verilog
wire [N-1:0]          Queued;
wire [N-1:0]          Leaving;
wire [N-1:0]          Joining;
wire [N-1:0]          Survive;
wire [N*N*(PW+2)-1:0] AheadChain;
wire [N*(PW+2)-1:0]   RemainChain;
wire [N*(PW+2)-1:0]   Rank;
wire [PW+1:0]         Remain;
wire [N*PW-1:0]       NextPosition;

genvar gi;
genvar gj;

// ---- who is leaving and who is joining, both judged against the current state
generate
	for (gi = 0; gi < N; gi = gi + 1) begin : Cores
		assign Queued[gi]  = (Position[gi*PW +: PW] != {PW{1'b0}}) ? 1'b1 : 1'b0;
		assign Head[gi]    = (Position[gi*PW +: PW] == {{(PW-1){1'b0}},{1'b1}}) ? 1'b1 : 1'b0;
	end
endgenerate
```

</details>

<div dir="rtl">

- `Leaving`: `Dequeue` فقط برای هسته‌ای حساب می‌شود که در صف باشد.
- `Joining`: `Enqueue` برای هسته‌ای که در صف نیست، **یا** در همین کلاک خارج می‌شود (از جلوی صف به ته صف).
- `Survive`: در صف بود و نمی‌رود.

</div>

<details>
<summary dir="rtl">کد دقیق Leaving و Joining و Survive (خط 80 تا 84 در MC_Queue.v)</summary>

```verilog
// a Dequeue counts only if the core is queued at all
assign Leaving = Dequeue & Queued;
// a core joins if it is not queued, or leaves its place this cycle (front to back)
assign Joining = Enqueue & (~Queued | Dequeue);
assign Survive = Queued & ~Leaving;
```

</details>

<div dir="rtl">

### ۲-۴. جایگاه تازه چطور حساب می‌شود؟

برای هر هسته سه عدد ساخته می‌شود:

- `AheadChain`: چند نفر **جلوتر از من** همین الان می‌روند. جایگاه تازه‌ی من = جایگاه قبلی منهای این عدد.
- `RemainChain`: چند نفر می‌مانند. آخرین عددش `Remain` است.
- `Rank`: چند نفر **با شماره‌ی کمتر از من** همین الان وارد می‌شوند.

جایگاه تازه‌ی کسی که وارد می‌شود: `Remain + Rank + 1`. یعنی ته صف، به ترتیب شماره‌ی هسته. پس دو نفر هرگز
یک جا نمی‌گیرند.

طبق توضیح فایل، همه‌ی مقایسه‌ها با **همان** حالت قبلی انجام می‌شوند. پس `N×N` مقایسه مستقل‌اند و مدار یک
زنجیره‌ی `N` مرحله‌ای کم‌کردن نمی‌سازد. جمع‌ها `PW+2` بیت پهنا دارند، چون قبل از این‌که حد `N` برقرار
شود ساخته می‌شوند.

</div>

<details>
<summary dir="rtl">کد دقیق AheadChain و RemainChain و Rank (خط 86 تا 112 در MC_Queue.v)</summary>

```verilog
generate
	for (gi = 0; gi < N; gi = gi + 1) begin : Places
		// departures strictly ahead of core gi
		for (gj = 0; gj < N; gj = gj + 1) begin : Ahead
			if (gj == 0) begin : First
				assign AheadChain[(gi*N+gj)*(PW+2) +: PW+2] =
					{{(PW+1){1'b0}},{(Leaving[gj] & (Position[gj*PW +: PW] < Position[gi*PW +: PW]))}};
			end
			else begin : Next
				assign AheadChain[(gi*N+gj)*(PW+2) +: PW+2] = AheadChain[(gi*N+gj-1)*(PW+2) +: PW+2] +
					{{(PW+1){1'b0}},{(Leaving[gj] & (Position[gj*PW +: PW] < Position[gi*PW +: PW]))}};
			end
		end

		// survivors (for the arrivals) and joiners with a lower index (the rank)
		if (gi == 0) begin : First
			assign RemainChain[gi*(PW+2) +: PW+2] = {{(PW+1){1'b0}},{Survive[gi]}};
			assign Rank[gi*(PW+2) +: PW+2]        = {(PW+2){1'b0}};
		end
		else begin : Next
			assign RemainChain[gi*(PW+2) +: PW+2] = RemainChain[(gi-1)*(PW+2) +: PW+2] + {{(PW+1){1'b0}},{Survive[gi]}};
			assign Rank[gi*(PW+2) +: PW+2]        = Rank[(gi-1)*(PW+2) +: PW+2] + {{(PW+1){1'b0}},{Joining[gi-1]}};
		end
	end
endgenerate

assign Remain = RemainChain[(N-1)*(PW+2) +: PW+2];
```

</details>

<div dir="rtl">

</div>

<details>
<summary dir="rtl">کد دقیق جایگاه تازه (خط 114 تا 123 در MC_Queue.v)</summary>

```verilog
// ---- next place: joiners at the back, survivors move up, the rest leave
generate
	for (gi = 0; gi < N; gi = gi + 1) begin : Next
		wire [PW+1:0] Place;
		assign Place = Remain + Rank[gi*(PW+2) +: PW+2] + {{(PW+1){1'b0}},{1'b1}};
		assign NextPosition[gi*PW +: PW] = (Joining[gi]) ? Place[PW-1:0] :
		                                   (Survive[gi]) ? (Position[gi*PW +: PW] - AheadChain[(gi*N+N-1)*(PW+2) +: PW]) :
		                                                   {PW{1'b0}};
	end
endgenerate
```

</details>

<div dir="rtl">

### ۲-۵. تنها always block

`Position` در هر کلاک جایگاه تازه را می‌گیرد. `Empty` و `Waiting` از روی آن ساخته می‌شوند.

</div>

<details>
<summary dir="rtl">کد دقیق always block و Empty و Waiting (خط 125 تا 138 در MC_Queue.v)</summary>

```verilog
always @ (posedge Clk, posedge Reset) begin

if(Reset)
	Position <= {(N*PW){1'b0}};
else
	Position <= NextPosition;

end

assign Empty   = ~(|Queued);
// in line but not at the front: an arbiter turns this into stall lines
assign Waiting = Queued & ~Head;

endmodule
```

</details>

<div dir="rtl">

### ۲-۶. مثال با سه هسته

حالت اول: هسته‌ی 0 در جایگاه 1، هسته‌ی 1 در جایگاه 2، هسته‌ی 2 در صف نیست.

در یک کلاک: هسته‌ی 0 خارج می‌شود (`Dequeue[0]`) و هسته‌ی 2 وارد می‌شود (`Enqueue[2]`).

1. `Leaving = 001`، `Joining = 100`، `Survive = 010`.
2. هسته‌ی 1: یک نفر جلوترش می‌رود (هسته‌ی 0 با جایگاه 1 < 2). جایگاه تازه = 2 − 1 = **1**.
3. `Remain = 1` (فقط هسته‌ی 1 می‌ماند).
4. هسته‌ی 2: `Rank = 0` (هیچ واردشونده‌ای با شماره‌ی کمتر نیست). جایگاه = 1 + 0 + 1 = **2**.

مثال دوم: صف خالی است و هسته‌های 1 و 2 در یک کلاک وارد می‌شوند. `Remain = 0`. هسته‌ی 1: `Rank = 0` →
جایگاه 1. هسته‌ی 2: `Rank = 1` → جایگاه 2. به ترتیب شماره.

### ۲-۷. `MC_Queue` در `MC_LayerArbiter`

در arbiter یک layer مشترک: `Enqueue = Request` (همان `ip_start`)، `Dequeue = Release`. اول صف صاحب layer
است (`Owner = Head`) و بقیه‌ی صف صبر می‌کنند (`Stall = Waiting`). فصل آن ماژول جدا نوشته می‌شود.

</div>

<details>
<summary dir="rtl">کد دقیق MC_Queue در MC_LayerArbiter (خط 43 تا 55 در MC_LayerArbiter.v)</summary>

```verilog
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
```

</details>

<div dir="rtl">

## ۳. `MC_Result`: پوسته‌ای نازک دور `MC_Queue`

### ۳-۱. ایده

توضیح فایل می‌گوید: ترتیب جواب‌ها همان مسئله‌ی ترتیب صاحبان یک layer است، پس همان ماژول است. `MC_Result`:

1. وقتی هسته‌ای تمام می‌کند (`Finish`)، جوابش (`Payload`) را نگه می‌دارد و او را وارد صف می‌کند.
2. جواب اول صف را بیرون می‌دهد.
3. وقتی بیرون جواب را برداشت (`Valid & Ready`)، آن هسته را از صف خارج می‌کند.

### ۳-۲. portها و parameterها

| port | جهت | یعنی چه |
|---|---|---|
| `Finish[i]` | ورودی | هسته‌ی `i` همین الان تمام کرد |
| `Payload` | ورودی | جواب همه‌ی هسته‌ها کنار هم، هر کدام `RW` بیت |
| `CoreId` | خروجی | شماره‌ی هسته‌ی صاحب جواب: `1` تا `N`. `0` یعنی جوابی نیست |
| `Result` | خروجی | جواب اول صف |
| `Valid` | خروجی | جوابی آماده است (صف خالی نیست) |
| `Ready` | ورودی | بیرون جواب را برمی‌دارد |
| `Queued[i]` | خروجی | جواب هسته‌ی `i` هنوز اینجا منتظر است |

- `N = 3`: تعداد هسته‌ها.
- `RW = 64`: پهنای یک جواب (`MC_Top` مقدار دیگری می‌دهد، بخش ۴).
- `IDW`: پهنای `CoreId`، از `N` حساب می‌شود. `PW = IDW`.

چرا شماره‌ها از `1` شروع می‌شوند؟ چون `0` یعنی «در صف نیست» یا «جوابی نیست». هر دو پهنا از `N` حساب
می‌شوند، پس شماره‌ی هسته‌ی آخر هرگز دور نمی‌زند و `0` نمی‌شود.

</div>

<details>
<summary dir="rtl">کد دقیق portها و سیم‌ها (خط 35 تا 56 در MC_Result.v)</summary>

```verilog
module MC_Result
	#(parameter N   = 3,
	  parameter RW  = 64,
	  parameter IDW = (N < 2) ? 1 : (N < 4) ? 2 : (N < 8) ? 3 : (N < 16) ? 4 : 5,
	  parameter PW  = IDW)
	 (input                 Clk,
	  input                 Reset,
	  input      [N-1:0]    Finish,
	  input      [N*RW-1:0] Payload,
	  output     [IDW-1:0]  CoreId,
	  output     [RW-1:0]   Result,
	  output                Valid,
	  input                 Ready,
	  output     [N-1:0]    Queued
    );

wire [N-1:0]     Head;
wire [N*PW-1:0]  Place;
wire             Empty;
wire [N-1:0]     Taken;
wire [N*IDW-1:0] CoreIdChain;
wire [N*RW-1:0]  ResultChain;
```

</details>

<div dir="rtl">

### ۳-۳. `Taken`: کِی جواب برداشته شد

`Taken = Head & (~Empty & Ready)`. یعنی هسته‌ی اول صف، در کلاکی که صف خالی نیست و بیرون `Ready` دارد.

این پالس یک‌کلاکی است، همان چیزی که `MC_Queue` لازم دارد: اول صف در کلاک بعد از خروج عوض می‌شود.

`Enqueue` هم مستقیم `Finish` است، که خودش پالس است.

</div>

<details>
<summary dir="rtl">کد دقیق Taken و صف (خط 58 تا 71 در MC_Result.v)</summary>

```verilog
// A core joins when it finishes and leaves the moment its result is TAKEN.
// Both are one clock wide, as MC_Queue requires: Head & Ready is one clock per
// transfer, because the head changes the clock after it leaves.
assign Taken = Head & {N{~Empty & Ready}};

MC_Queue #(.N(N)) Order
	(.Clk(Clk),
	 .Reset(Reset),
	 .Enqueue(Finish),
	 .Dequeue(Taken),
	 .Head(Head),
	 .Waiting(),
	 .Position(Place),
	 .Empty(Empty));
```

</details>

<div dir="rtl">

### ۳-۴. هر هسته: نگه داشتن جواب و انتخاب اول صف

یک `generate` برای هر هسته:

- `Queued[i]`: جایگاهش صفر نیست (اول صف هم حساب است).
- `Hold`: یک register. در لبه‌ی `Finish[i]` جواب هسته را می‌گیرد. چون خروجی‌های هسته فقط در همان لحظه
  معتبرند.
- یک زنجیره از هسته‌ی آخر به اول: اگر `Head[i]` است، شماره و جواب `i`، وگرنه همان چیزی که از `i+1` آمده.
  در نتیجه کمترین شماره برنده است. ولی `Head` one-hot است، پس در عمل همیشه فقط یک نفر هست.

</div>

<details>
<summary dir="rtl">کد دقیق generate هر هسته (خط 73 تا 105 در MC_Result.v)</summary>

```verilog
genvar gi;

generate
	for (gi = 0; gi < N; gi = gi + 1) begin : Cores
		localparam [IDW-1:0] CoreNumber = gi + 1;   // ids are 1..N, 0 means none
		reg [RW-1:0] Hold;

		// still waiting: any core with a place, the head included
		assign Queued[gi] = (Place[gi*PW +: PW] != {PW{1'b0}}) ? 1'b1 : 1'b0;

		// latched on Finish: the core's outputs are valid only then
		always @ (posedge Clk, posedge Reset) begin

		if(Reset)
			Hold <= {RW{1'b0}};
		else if(Finish[gi])
			Hold <= Payload[gi*RW +: RW];
		else
			Hold <= Hold;

		end

		// emit the head; the lowest-numbered head wins (Head is one-hot)
		if (gi == N-1) begin : Last
			assign CoreIdChain[gi*IDW +: IDW] = (Head[gi]) ? CoreNumber : {IDW{1'b0}};
			assign ResultChain[gi*RW +: RW]   = (Head[gi]) ? Hold       : {RW{1'b0}};
		end
		else begin : Next
			assign CoreIdChain[gi*IDW +: IDW] = (Head[gi]) ? CoreNumber : CoreIdChain[(gi+1)*IDW +: IDW];
			assign ResultChain[gi*RW +: RW]   = (Head[gi]) ? Hold       : ResultChain[(gi+1)*RW +: RW];
		end
	end
endgenerate
```

</details>

<div dir="rtl">

</div>

<details>
<summary dir="rtl">کد دقیق خروجی‌ها (خط 107 تا 111 در MC_Result.v)</summary>

```verilog
assign CoreId = CoreIdChain[IDW-1:0];
assign Result = ResultChain[RW-1:0];
assign Valid  = ~Empty;

endmodule
```

</details>

<div dir="rtl">

### ۳-۵. یک خطر و راه حلش

اول صف تا وقتی `Ready` نیامده **ثابت** می‌ماند. پس اگر بیرون کند باشد، صف هم می‌ایستد. حالا فرض کنید
جواب هسته‌ی 1 هنوز در صف است و هسته‌ی 1 یک read دیگر را تمام کند. `Hold` او بازنویسی می‌شد و جواب اول گم
می‌شد.

راه حل: `MC_Result` با `Queued` می‌گوید چه کسی هنوز جواب منتظر دارد. `MC_Top` به آن هسته read تازه
نمی‌دهد تا جوابش برداشته شود. پس هسته‌ای که در صف است نمی‌تواند دوباره تمام کند.

## ۴. اتصال به `MC_Top`

### ۴-۱. جواب هر هسته چه دارد؟

`MC_Top` جواب هر هسته را از شش تکه می‌سازد:

</div>

<details>
<summary dir="rtl">کد دقیق ساختن Payload (خط 590 تا 599 در MC_Top.v)</summary>

```verilog
// results leave in finish order
generate
	for (gi = 0; gi < NC; gi = gi + 1) begin : Payloads
		assign CorePayload[gi*RW +: RW] = {BufferReadId[gi*RDIW +: RDIW],
		                                   ChunkCounter_v[gi*NBNC +: NBNC],
		                                   OutLow_v[gi*MIW +: MIW],
		                                   OutHigh_v[gi*MIW +: MIW],
		                                   True_v[gi], False_v[gi]};
	end
endgenerate
```

</details>

<div dir="rtl">

![payload](fig/MC_Result/fig_payload.svg)

| تکه | پهنا | یعنی چه |
|---|---|---|
| `BufferReadId` | `RDIW` | شماره‌ی read (از `MC_Buffer`) |
| `ChunkCounter_v` | `NBNC` | شمارنده‌ی chunk هسته |
| `OutLow_v` | `MIW` | جواب lane L |
| `OutHigh_v` | `MIW` | جواب lane H |
| `True_v`, `False_v` | 1 و 1 | دو بیت نتیجه‌ی هسته |

پس `RW = RDIW + NBNC + 2*MIW + 2`. با پیش‌فرض‌های `MC_Top` (`RDIW = 16`، `NBNC = 8`، `MIW = 24`) می‌شود
`16 + 8 + 48 + 2 = 74` بیت. `RIDW` (پهنای `ResultCore`) با `NC = 4` برابر `3` است، همان `IDW` در
`MC_Result`.

### ۴-۲. ثبت اختیاری (`PIPEFIN`)

با `PIPEFIN = 1` یک register بین هسته‌ها و صف قرار می‌گیرد. جواب در همان لبه‌ی `Finish` گرفته می‌شود، پس
شماره‌ی read همانی است که buffer موقع تمام شدن هسته داشت. `FinishInFlight` آن یک کلاک را پوشش می‌دهد. با
`PIPEFIN = 0` (پیش‌فرض) مستقیم وصل است.

</div>

<details>
<summary dir="rtl">کد دقیق PIPEFIN (خط 601 تا 636 در MC_Top.v)</summary>

```verilog
// WORK-PIPEFIN-01: optional register between the cores and the queue. The payload
// is captured on the same edge as Finish, so the read id is the one the buffer held
// when the core finished (ReleaseRead moves the buffer on only after that edge).
generate
	if (PIPEFIN) begin : FinishPipe
		reg [NC*RW-1:0] CorePayload_Q;
		reg [NC-1:0]    Finish_Q;

		always @ (posedge Clk, posedge Reset) begin

		if(Reset)
			CorePayload_Q <= {(NC*RW){1'b0}};
		else
			CorePayload_Q <= CorePayload;

		end

		always @ (posedge Clk, posedge Reset) begin

		if(Reset)
			Finish_Q <= {NC{1'b0}};
		else
			Finish_Q <= Finish_v;

		end

		assign ResultPayload  = CorePayload_Q;
		assign ResultFinish   = Finish_Q;
		assign FinishInFlight = Finish_Q;
	end
	else begin : FinishDirect
		assign ResultPayload  = CorePayload;
		assign ResultFinish   = Finish_v;
		assign FinishInFlight = {NC{1'b0}};
	end
endgenerate
```

</details>

<div dir="rtl">

### ۴-۳. نمونه‌ی `MC_Result` و تقسیم جواب

`ResultWord` به همان شش تکه برمی‌گردد و به pinهای بیرون می‌رود: `ResultId`، `ResultChunks`، `ResultLow`،
`ResultHigh`، `ResultTrue`، `ResultFalse`. `CoreId` می‌شود `ResultCore`.

</div>

<details>
<summary dir="rtl">کد دقیق MC_Result در MC_Top (خط 638 تا 653 در MC_Top.v)</summary>

```verilog
MC_Result
	#(.N  (NC),
	  .RW (RW))
	  Results
	 (.Clk     (Clk),
	  .Reset   (Reset),
	  .Finish  (ResultFinish),
	  .Payload (ResultPayload),
	  .CoreId  (ResultCore),
	  .Result  (ResultWord),
	  .Valid   (ResultValid),
	  .Ready   (ResultReady),
	  .Queued  (ResultQueued)
    );

assign {ResultId, ResultChunks, ResultLow, ResultHigh, ResultTrue, ResultFalse} = ResultWord;
```

</details>

<div dir="rtl">

### ۴-۴. سه جای دیگر که `MC_Top` از `MC_Result` استفاده می‌کند

1. **نگه داشتن read تازه:** به هسته‌ای که جوابش در صف است (`ResultQueued`) یا در register است
   (`FinishInFlight`) داده‌ی تازه نمی‌رسد (بخش ۳-۵).

</div>

<details>
<summary dir="rtl">کد دقیق InputDataReady_v (خط 516 تا 520 در MC_Top.v)</summary>

```verilog
// IMP-OUT-01: MC_Result holds ONE place per core, so the feed to a core is withheld
// while its previous result still waits there: it cannot begin, so it cannot
// finish twice. With PIPEFIN the result reaches the queue one clock later;
// FinishInFlight covers that clock (zero when PIPEFIN = 0).
assign InputDataReady_v = FeedValid & ~(ResultQueued | FinishInFlight);
```

</details>

<div dir="rtl">

2. **تنظیم تازه:** `CfgReady` فقط وقتی `1` است که هیچ جوابی منتظر نباشد (`~ResultValid`).

</div>

<details>
<summary dir="rtl">کد دقیق CfgReady (خط 405 تا 410 در MC_Top.v)</summary>

```verilog
// FND-RSP4-08: acceptance is atomic across the array: every buffer takes the new
// length on the same clock or none does. CfgReady is high only while every buffer
// is quiescent, no rejected configuration waits for ErrorAck and no result is in
// flight (ResultValid is MC_Result's not-empty flag).
assign CfgReady  = (&BufferCfgReady) & ~ErrorValid & ~ResultValid;
assign CfgAccept = CfgValid & CfgReady;
```

</details>

<div dir="rtl">

3. **شمارش جواب‌ها:** `ReadsDone` تعداد **انتقال‌ها** را می‌شمارد (`ResultValid & ResultReady`)، نه
   کلاک‌هایی که `ResultValid` بالاست. چون اول صف تا برداشته شدن ثابت می‌ماند.

</div>

<details>
<summary dir="rtl">کد دقیق ReadsDone (خط 417 تا 427 در MC_Top.v)</summary>

```verilog
// count TRANSFERS, not cycles of ResultValid: the head is held until taken
always @ (posedge Clk, posedge Reset) begin

if(Reset)
	ReadsDone <= {NBNR{1'b0}};
else if(ResultValid & ResultReady)
	ReadsDone <= ReadsDone + {{(NBNR-1){1'b0}},{1'b1}};
else
	ReadsDone <= ReadsDone;

end
```

</details>

<div dir="rtl">

در testbench (`sim/tb_fgema.v`) ورودی `ResultReady` همیشه `1` است. پس هر جواب در همان کلاکی که آماده شد
برداشته می‌شود. با `NC = 4`، `L = 1024` و 500 read، جواب هر 500 read با GEMA یکی است (500/500).

## ۵. خلاصه

- `MC_Queue` صفی است با یک جا برای هر هسته. جایگاه‌ها همیشه `1` تا `k` هستند.
- خروج از جایگاه خود، جلو آمدن فقط برای پشت‌سری‌ها، و ورود به ته صف به ترتیب شماره.
- `MC_Result` جواب هر هسته را در `Finish` نگه می‌دارد و جواب‌ها را به ترتیب تمام شدن بیرون می‌دهد.
- اول صف تا `Ready` ثابت می‌ماند. `MC_Top` با `Queued` نمی‌گذارد هسته‌ای دو بار تمام کند.

</div>
