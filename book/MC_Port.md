<div dir="rtl">

# `MC_Port.v` و `MC_PortPool.v`: اشتراک DRAM بین هسته‌ها

**در یک جمله:** همه‌ی هسته‌ها با هم فقط دو کانال DRAM دارند (`_L` و `_H`). `MC_Port` یک کانال را نوبتی
بین چند درخواست‌کننده تقسیم می‌کند و یادش می‌ماند هر جواب مال کیست. `MC_PortPool` دو `MC_Port` را کنار
هم می‌گذارد و هسته‌ها را بین دو کانال پخش می‌کند.

- فایل اصلی GEMA: ندارد. این دو فایل کد تازه‌ی FGEMA هستند (لایه‌ی مدیریت). در GEMA فقط یک هسته بود و
  مستقیم به DRAM وصل می‌شد.
- فایل‌های FGEMA: [rtl/MC_Port.v](../rtl/MC_Port.v) (۲۹۵ خط) و [rtl/MC_PortPool.v](../rtl/MC_PortPool.v)
  (۷۱۲ خط)
- تعداد تغییر: علامت `MCGEMA CHANGE` ندارند، چون کل فایل تازه است. به همان سبک کد GEMA نوشته شده‌اند.
- پیش‌نیاز: بخش‌های ۱ تا ۳ فصل [LISA.v](LISA.md) (lane های L و H، strobe، DRAM).

## ۱. مسئله چیست؟

هر هسته دو lane دارد: L (کران پایین) و H (کران بالا). هر lane جداگانه از DRAM داده‌ی genome می‌خواند.

در GEMA یک هسته بود. lane L به کانال `_L` وصل بود و lane H به کانال `_H`. با چهار هسته، ۸ lane داریم،
ولی هنوز فقط دو کانال هست. پس یک نفر باید نوبت بدهد.

![pool](fig/MC_Port/fig_pool.svg)

### زبان DRAM

طبق توضیح سر فایل `MC_Port.v`، رابط memory در GEMA این‌طور کار می‌کند:

1. درخواست‌کننده یک **strobe** می‌فرستد: `Read` فقط یک کلاک `1` می‌شود، همراه با آدرس و دو بیت کناری
   `Burst` و `BurstEnd`.
2. چند کلاک بعد، memory با `Ready` جواب می‌دهد و داده را روی `MemData` می‌گذارد.
3. `Ready` **برچسب ندارد**. یعنی نمی‌گوید این جواب مال کدام درخواست است.

مثل باجه‌ی بانکی که کارمندش فقط می‌گوید «بفرمایید!» و اسم کسی را نمی‌گوید. اگر چند نفر در صف باشند، یکی
باید یادداشت کند که چه کسی اول آمد. این یادداشت همان **tag** است.

یک نکته‌ی مهم دیگر: مدل DRAM در testbench (`sim/tb_fgema.v`) همان مدل خود GEMA است (`tRCD = 11`،
`tCAS = 11`). این مدل **blocking** است: درخواست را می‌گیرد، `#tCAS` صبر می‌کند و بعد جواب می‌دهد. اگر در
این فاصله strobe دیگری برسد، گم می‌شود. برای همین `MC_Port` در هر لحظه فقط **یک** درخواست در راه دارد.

## ۲. `MC_Port`: یک کانال، چند درخواست‌کننده

### ۲-۱. portها

`N` درخواست‌کننده از یک طرف، یک کانال memory از طرف دیگر.

| port | جهت | یعنی چه |
|---|---|---|
| `ReqAddress`, `ReqRead`, `ReqBurst`, `ReqBurstEnd`, `ReqFirstWord` | ورودی | درخواست‌های `N` درخواست‌کننده، کنار هم در یک بردار |
| `ReqReady`, `ReqData` | خروجی | جواب هر درخواست‌کننده |
| `MemAddress`, `MemRead`, `MemBurst`, `MemBurstEnd`, `MemFirstWord` | خروجی | strobe رو به memory |
| `MemReady`, `MemData` | ورودی | جواب memory (بدون برچسب) |
| `Grant` | خروجی | چه کسی در همین کلاک نوبت گرفت (one-hot) |
| `PeerGrant` | ورودی | فقط با `EXCLUDE = 1`: کسانی که کانال دیگر گرفته است |
| `Deferred` | خروجی | strobe آمد ولی نوبت نگرفت |
| `AnswerAddress` | خروجی | آدرس درخواستی که الان در راه است (فقط برای خواندن) |

parameterها و مقدار پیش‌فرض:

- `N = 3`: تعداد درخواست‌کننده‌ها.
- `AW = 25`: پهنای آدرس.
- `DW = 66`: پهنای داده.
- `EXCLUDE = 0`: اگر `1` باشد، port با یک port دیگر همکاری می‌کند (بخش ۳-۷).

</div>

<details>
<summary dir="rtl">کد دقیق portها (خط 52 تا 77 در MC_Port.v)</summary>

```verilog
module MC_Port
	#(parameter N       = 3,
	  parameter AW      = 25,
	  parameter DW      = 66,
	  parameter EXCLUDE = 0)
	 (input                 Clk,
	  input                 Reset,
	  input      [N*AW-1:0] ReqAddress,
	  input      [N-1:0]    ReqRead,
	  input      [N-1:0]    ReqBurst,
	  input      [N-1:0]    ReqBurstEnd,
	  input      [N-1:0]    ReqFirstWord,
	  output     [N-1:0]    ReqReady,
	  output     [N*DW-1:0] ReqData,
	  output     [AW-1:0]   MemAddress,
	  output                MemRead,
	  output                MemBurst,
	  output                MemBurstEnd,
	  output                MemFirstWord,
	  input                 MemReady,
	  input      [DW-1:0]   MemData,
	  output     [N-1:0]    Deferred,
	  input      [N-1:0]    PeerGrant,
	  output     [N-1:0]    Grant,
	  output     [AW-1:0]   AnswerAddress
    );
```

</details>

<div dir="rtl">

### ۲-۲. پنج قانون `MC_Port`

این قانون‌ها در توضیح سر فایل آمده‌اند. با مثال بانک:

1. **کسی که نوبت نگرفت، فراموش نمی‌شود.** strobe او **نگه داشته** (latch) می‌شود و بعداً از طرف خودش
   دوباره فرستاده می‌شود. او فقط کمی بیشتر صبر می‌کند.
2. **فقط یک نفر پشت باجه.** چون مدل memory blocking است، در هر لحظه فقط یک درخواست در راه است. پس یادداشت
   «چه کسی در راه است» فقط یک خانه است: `Head`.
3. **رفتن و آمدن در یک کلاک.** `MemoryController` در GEMA یک Mealy machine است: در همان کلاکی که `Ready`
   را می‌بیند، strobe بعدی را بالا می‌برد. پس کسی که جوابش همین الان رسید، می‌تواند در همین کلاک دوباره
   درخواست بدهد. اسم این حالت `Freeing` است.
4. **آدرس روی سیم می‌ماند.** مدل memory آدرس را بعد از `#tCAS` می‌خواند. پس بین دو strobe، port آدرس
   درخواستِ در راه را روی `MemAddress` نگه می‌دارد.
5. **جواب نگه داشته می‌شود.** GEMA داده را **بعد** از لبه‌ی `Ready` در یک BRAM می‌نویسد، نه روی خود لبه.
   پس آخرین جواب هر درخواست‌کننده تا جواب بعدی‌اش ثابت می‌ماند.

![port](fig/MC_Port/fig_port.svg)

### ۲-۳. حافظه‌ی داخلی (registerها)

| register | یعنی چه |
|---|---|
| `Pending[i]` | strobe درخواست‌کننده‌ی `i` یا نگه داشته شده یا در راه است |
| `Issued[i]` | ... و به memory فرستاده شده است |
| `LatchedAddress`, `LatchedBurst`, `LatchedBurstEnd`, `LatchedFirstWord` | نسخه‌ی نگه‌داشته‌ی هر درخواست |
| `HeldData` | آخرین جواب هر درخواست‌کننده |
| `InFlight` | یک درخواست در راه است |
| `Head` | one-hot: کسی که درخواستش در راه است (وقتی بیکار است: درخواست‌کننده‌ی 0) |
| `PriorityMask` | برای نوبت چرخشی: درخواست‌کننده‌های **بعد** از آخرین برنده |

</div>

<details>
<summary dir="rtl">کد دقیق registerها و سیم‌ها (خط 79 تا 118 در MC_Port.v)</summary>

```verilog
localparam [N-1:0] FIRST = {{N{1'b0}},1'b1};

reg  [N-1:0]    Pending;           // a strobe of this requester is latched or in flight
reg  [N-1:0]    Issued;            // ... and it has been sent to the memory
reg  [N*AW-1:0] LatchedAddress;
reg  [N-1:0]    LatchedBurst;
reg  [N-1:0]    LatchedBurstEnd;
reg  [N-1:0]    LatchedFirstWord;
reg  [N*DW-1:0] HeldData;
reg             InFlight;
reg  [N-1:0]    Head;              // one-hot: the requester in flight (requester 0 when idle)
reg  [N-1:0]    PriorityMask;      // round robin: requesters after the last one granted

wire            Pop;
wire [N-1:0]    Freeing;
wire [N-1:0]    Busy;
wire [N-1:0]    Want;
wire            Room;
wire [N-1:0]    Excluded;
wire [N-1:0]    Eligible;
wire [N-1:0]    Masked;
wire [N-1:0]    SeenMasked;
wire [N-1:0]    SeenEligible;
wire [N-1:0]    FirstMasked;
wire [N-1:0]    FirstEligible;
wire [N-1:0]    AfterGrant;
wire            Fire;
wire            Replay;
wire [N-1:0]    Latch;
wire [N-1:0]    Load;
wire [N-1:0]    Cancel;
wire [AW-1:0]   GrantReqAddress;
wire [AW-1:0]   GrantLatchedAddress;
wire            GrantReqBurst;
wire            GrantReqBurstEnd;
wire            GrantReqFirstWord;
wire            GrantLatchedBurst;
wire            GrantLatchedBurstEnd;
wire            GrantLatchedFirstWord;
wire [AW-1:0]   HeadAddress;
```

</details>

<div dir="rtl">

### ۲-۴. چه کسی می‌تواند نوبت بگیرد؟

این چند خط قلب ماژول‌اند:

- `Pop`: جواب در راه همین الان رسید (`MemReady & InFlight`).
- `Freeing`: صاحب همان جواب (`Head` وقتی `Pop` است).
- `Busy`: کسی که کار نیمه‌تمام دارد، به‌جز کسی که همین الان آزاد می‌شود.
- `Want`: یا strobe تازه دارد و `Busy` نیست، یا strobe نگه‌داشته‌ای دارد که هنوز فرستاده نشده.
- `Room`: جا برای درخواست تازه هست: یا چیزی در راه نیست، یا همین الان جوابش رسید.
- `Eligible`: کسانی که `Want` دارند، جا هست، و کانال دیگر آن‌ها را نگرفته است.

</div>

<details>
<summary dir="rtl">کد دقیق Pop تا Eligible (خط 120 تا 127 در MC_Port.v)</summary>

```verilog
// the requester whose answer pops this edge is free to issue this edge
assign Pop      = MemReady & InFlight;
assign Freeing  = Head & {N{Pop}};
assign Busy     = Pending & ~Freeing;
assign Want     = (ReqRead & ~Busy) | (Pending & ~Issued & ~Freeing);
assign Room     = ~InFlight | MemReady;
assign Excluded = (EXCLUDE != 0) ? PeerGrant : {N{1'b0}};
assign Eligible = Want & {N{Room}} & ~Excluded;
```

</details>

<div dir="rtl">

### ۲-۵. نوبت چرخشی (round robin)

قانون: از بین `Eligible`ها، **اولین کسی که بعد از برنده‌ی قبلی است** برنده می‌شود. اگر بعد از او کسی
نباشد، اولین نفر از اول صف.

مثال با `N = 4`: برنده‌ی قبلی درخواست‌کننده‌ی 1 بود، پس `PriorityMask = 1100` (یعنی 2 و 3). حالا 0 و 3
می‌خواهند. `Masked = 1000` (فقط 3)، پس 3 برنده است. اگر فقط 0 می‌خواست، `Masked` خالی بود و 0 برنده
می‌شد.

برای پیدا کردن «اولین» از یک زنجیره در `generate` استفاده شده است. `SeenMasked[i]` یعنی «کسی قبل از `i`
در `Masked` هست». `AfterGrant[i]` یعنی «برنده قبل از `i` است»، که در لبه‌ی بعد `PriorityMask` می‌شود.

</div>

<details>
<summary dir="rtl">کد دقیق نوبت چرخشی (خط 129 تا 152 در MC_Port.v)</summary>

```verilog
// round robin: the lowest eligible requester after the last one granted,
// otherwise the lowest eligible one
assign Masked   = Eligible & PriorityMask;

genvar gi;
generate
	for (gi = 0; gi < N; gi = gi + 1) begin : Chains
		if (gi == 0) begin : First
			assign SeenMasked[gi]   = 1'b0;
			assign SeenEligible[gi] = 1'b0;
			assign AfterGrant[gi]   = 1'b0;
		end
		else begin : Next
			assign SeenMasked[gi]   = SeenMasked[gi-1]   | Masked[gi-1];
			assign SeenEligible[gi] = SeenEligible[gi-1] | Eligible[gi-1];
			assign AfterGrant[gi]   = AfterGrant[gi-1]   | Grant[gi-1];
		end
		assign FirstMasked[gi]   = Masked[gi]   & ~SeenMasked[gi];
		assign FirstEligible[gi] = Eligible[gi] & ~SeenEligible[gi];
	end
endgenerate

assign Grant    = (|Masked) ? FirstMasked : FirstEligible;
assign Fire     = |Grant;
```

</details>

<div dir="rtl">

### ۲-۶. تازه یا نگه‌داشته؟ (`Replay`)

اگر برنده `Busy` باشد، یعنی درخواستش قبلاً نگه داشته شده است. پس باید نسخه‌ی **نگه‌داشته** را فرستاد. اگر
`Busy` نباشد، strobe تازه‌اش را.

نکته‌ی ظریف: سنجش با `Busy` است، نه با `Pending`. کسی که همین الان جوابش رسید هنوز `Pending` است، ولی
strobe بعدی‌اش تازه است (قانون ۳).

</div>

<details>
<summary dir="rtl">کد دقیق Replay (خط 154 تا 157 در MC_Port.v)</summary>

```verilog
// a granted replay uses the LATCHED request, a live grant the live one; a
// replay is judged by Busy, not Pending: on the edge a requester's answer pops
// it is still Pending but its next strobe is live
assign Replay   = |(Grant & Busy);
```

</details>

<div dir="rtl">

برای برداشتن آدرس و بیت‌های برنده از بردارها، از `MC_Mux` استفاده شده است (یک mux با انتخاب one-hot).

</div>

<details>
<summary dir="rtl">کد دقیق muxها (خط 159 تا 167 در MC_Port.v)</summary>

```verilog
MC_Mux #(.N(N), .W(AW)) GrantReqAddressMux     (.Select(Grant), .DataIn(ReqAddress),       .DataOut(GrantReqAddress));
MC_Mux #(.N(N), .W(AW)) GrantLatchedAddressMux (.Select(Grant), .DataIn(LatchedAddress),   .DataOut(GrantLatchedAddress));
MC_Mux #(.N(N), .W(1))  GrantReqBurstMux       (.Select(Grant), .DataIn(ReqBurst),         .DataOut(GrantReqBurst));
MC_Mux #(.N(N), .W(1))  GrantReqBurstEndMux    (.Select(Grant), .DataIn(ReqBurstEnd),      .DataOut(GrantReqBurstEnd));
MC_Mux #(.N(N), .W(1))  GrantReqFirstWordMux   (.Select(Grant), .DataIn(ReqFirstWord),     .DataOut(GrantReqFirstWord));
MC_Mux #(.N(N), .W(1))  GrantLatchedBurstMux   (.Select(Grant), .DataIn(LatchedBurst),     .DataOut(GrantLatchedBurst));
MC_Mux #(.N(N), .W(1))  GrantLatchedBurstEndMux(.Select(Grant), .DataIn(LatchedBurstEnd),  .DataOut(GrantLatchedBurstEnd));
MC_Mux #(.N(N), .W(1))  GrantLatchedFirstWordMux(.Select(Grant), .DataIn(LatchedFirstWord), .DataOut(GrantLatchedFirstWord));
MC_Mux #(.N(N), .W(AW)) HeadAddressMux         (.Select(Head),  .DataIn(LatchedAddress),   .DataOut(HeadAddress));
```

</details>

<div dir="rtl">

### ۲-۷. خروجی رو به memory و جواب رو به درخواست‌کننده

- `MemRead = Fire`: یک strobe، فقط وقتی کسی برنده شد.
- `MemAddress`: در کلاک برنده شدن، آدرس برنده. در بقیه‌ی کلاک‌ها، آدرس درخواستِ در راه (`HeadAddress`).
  (قانون ۴)
- `ReqReady = Freeing`: جواب فقط به صاحبش می‌رسد. این همان کار tag است.
- `Deferred`: strobe آمد ولی نوبت نگرفت و قبلاً هم چیزی نگه داشته نشده بود.

</div>

<details>
<summary dir="rtl">کد دقیق خروجی‌ها (خط 169 تا 180 در MC_Port.v)</summary>

```verilog
// the address stays on the port for the whole transaction: between strobes
// it is the latched address of the request in flight
assign AnswerAddress = HeadAddress;
assign MemRead       = Fire;
assign MemAddress    = Fire ? (Replay ? GrantLatchedAddress : GrantReqAddress) : HeadAddress;
assign MemBurst      = Replay ? GrantLatchedBurst     : GrantReqBurst;
assign MemBurstEnd   = Replay ? GrantLatchedBurstEnd  : GrantReqBurstEnd;
assign MemFirstWord  = Replay ? GrantLatchedFirstWord : GrantReqFirstWord;

// the answer goes to the requester in flight
assign ReqReady      = Freeing;
assign Deferred      = ReqRead & ~Grant & ~Pending;
```

</details>

<div dir="rtl">

### ۲-۸. نگه داشتن و لغو

- `Latch`: strobe آمد، نوبت نگرفت، `Busy` نیست و کانال دیگر هم آن را نگرفته است. پس نگهش دار.
- `Load`: کِی نسخه‌ی نگه‌داشته پر شود: وقتی `Latch` است، **یا** وقتی strobe تازه نوبت گرفت. دومی لازم است
  چون آدرس درخواستِ در راه باید بعداً روی سیم بماند.
- `Cancel`: فقط با `EXCLUDE`. اگر کانال دیگر درخواستی را گرفت که اینجا نگه داشته شده بود، اینجا پاکش کن.
  به این ترتیب یک درخواست فقط یک بار به DRAM می‌رسد.

</div>

<details>
<summary dir="rtl">کد دقیق Latch و Load و Cancel (خط 182 تا 187 در MC_Port.v)</summary>

```verilog
// a strobe that is not granted is latched; a live grant is latched too, so its
// answer can be attributed. EXCLUDE: a latched copy the other channel took is
// dropped and nothing is latched for it
assign Latch         = ReqRead & ~Grant & ~Busy & ~Excluded;
assign Load          = Latch | (Grant & ~Busy);
assign Cancel        = Excluded & Pending & ~Issued;
```

</details>

<div dir="rtl">

### ۲-۹. سه always block مشترک

- `InFlight`: با `Fire` یک می‌شود، با `Pop` صفر. اگر هر دو در یک کلاک باشند، `Fire` برنده است (درخواست
  بعدی بلافاصله در راه است).
- `Head`: با `Fire` برنده را می‌گیرد. با `Pop` به درخواست‌کننده‌ی 0 برمی‌گردد.
- `PriorityMask`: با `Fire` می‌شود `AfterGrant`.

</div>

<details>
<summary dir="rtl">کد دقیق InFlight و Head و PriorityMask (خط 189 تا 224 در MC_Port.v)</summary>

```verilog
always @ (posedge Clk, posedge Reset) begin

if(Reset)
	InFlight <= 1'b0;
else if(Fire)
	InFlight <= 1'b1;
else if(Pop)
	InFlight <= 1'b0;
else
	InFlight <= InFlight;

end

always @ (posedge Clk, posedge Reset) begin

if(Reset)
	Head <= FIRST;
else if(Fire)
	Head <= Grant;
else if(Pop)
	Head <= FIRST;
else
	Head <= Head;

end

always @ (posedge Clk, posedge Reset) begin

if(Reset)
	PriorityMask <= {N{1'b1}};
else if(Fire)
	PriorityMask <= AfterGrant;
else
	PriorityMask <= PriorityMask;

end
```

</details>

<div dir="rtl">

### ۲-۱۰. registerهای هر درخواست‌کننده

یک `generate` برای هر درخواست‌کننده چهار always block می‌سازد:

- `Pending[i]`: با `Grant` یا `Latch` یک می‌شود. با `Cancel` یا `Freeing` صفر. چون شرط «یک شدن» اول
  آمده، کسی که در یک کلاک هم آزاد می‌شود و هم دوباره برنده می‌شود، `Pending` می‌ماند.
- `Issued[i]`: با `Grant` یک می‌شود. با `Latch` یا `Freeing` صفر.

</div>

<details>
<summary dir="rtl">کد دقیق Pending و Issued (خط 226 تا 253 در MC_Port.v)</summary>

```verilog
generate
	for (gi = 0; gi < N; gi = gi + 1) begin : Requesters

		always @ (posedge Clk, posedge Reset) begin

		if(Reset)
			Pending[gi] <= 1'b0;
		else if(Grant[gi] | Latch[gi])
			Pending[gi] <= 1'b1;
		else if(Cancel[gi] | Freeing[gi])
			Pending[gi] <= 1'b0;
		else
			Pending[gi] <= Pending[gi];

		end

		always @ (posedge Clk, posedge Reset) begin

		if(Reset)
			Issued[gi] <= 1'b0;
		else if(Grant[gi])
			Issued[gi] <= 1'b1;
		else if(Latch[gi] | Freeing[gi])
			Issued[gi] <= 1'b0;
		else
			Issued[gi] <= Issued[gi];

		end
```

</details>

<div dir="rtl">

- نسخه‌ی نگه‌داشته‌ی آدرس و بیت‌ها با `Load` پر می‌شود.

</div>

<details>
<summary dir="rtl">کد دقیق نسخه‌ی نگه‌داشته (خط 255 تا 276 در MC_Port.v)</summary>

```verilog
		always @ (posedge Clk, posedge Reset) begin

		if(Reset) begin
			LatchedAddress[gi*AW +: AW] <= {AW{1'b0}};
			LatchedBurst[gi]            <= 1'b0;
			LatchedBurstEnd[gi]         <= 1'b0;
			LatchedFirstWord[gi]        <= 1'b0;
		end
		else if(Load[gi]) begin
			LatchedAddress[gi*AW +: AW] <= ReqAddress[gi*AW +: AW];
			LatchedBurst[gi]            <= ReqBurst[gi];
			LatchedBurstEnd[gi]         <= ReqBurstEnd[gi];
			LatchedFirstWord[gi]        <= ReqFirstWord[gi];
		end
		else begin
			LatchedAddress[gi*AW +: AW] <= LatchedAddress[gi*AW +: AW];
			LatchedBurst[gi]            <= LatchedBurst[gi];
			LatchedBurstEnd[gi]         <= LatchedBurstEnd[gi];
			LatchedFirstWord[gi]        <= LatchedFirstWord[gi];
		end

		end
```

</details>

<div dir="rtl">

- `HeldData[i]` در لبه‌ی `Freeing[i]` داده را می‌گیرد. خروجی `ReqData[i]` در همان لبه داده‌ی زنده‌ی
  memory است و بعد از آن نسخه‌ی نگه‌داشته (قانون ۵).

</div>

<details>
<summary dir="rtl">کد دقیق HeldData و ReqData (خط 278 تا 295 در MC_Port.v)</summary>

```verilog
		always @ (posedge Clk, posedge Reset) begin

		if(Reset)
			HeldData[gi*DW +: DW] <= {DW{1'b0}};
		else if(Freeing[gi])
			HeldData[gi*DW +: DW] <= MemData;
		else
			HeldData[gi*DW +: DW] <= HeldData[gi*DW +: DW];

		end

		// live on the Ready edge, then the held copy until the next answer
		assign ReqData[gi*DW +: DW] = Freeing[gi] ? MemData : HeldData[gi*DW +: DW];

	end
endgenerate

endmodule
```

</details>

<div dir="rtl">

### ۲-۱۱. یک مثال قدم‌به‌قدم

سه درخواست‌کننده: r0، r1 و r2. اول همه بیکارند.

1. **کلاک 1:** r0 و r1 هم‌زمان strobe می‌فرستند. `Room = 1` و `PriorityMask = 111`. r0 برنده است
   (`Grant = 001`). r1 نوبت نگرفت، پس `Latch` می‌شود: `Pending[1] = 1` و `Issued[1] = 0`. در لبه:
   `InFlight = 1`، `Head = r0`، `PriorityMask = 110`.
2. **کلاک‌های بعد:** memory هنوز جواب نداده. `Room = 0`، پس هیچ‌کس برنده نمی‌شود. `MemAddress` آدرس r0 را
   نگه می‌دارد.
3. **کلاک جواب:** `MemReady = 1`. پس `Pop = 1` و `Freeing = r0`. r0 جوابش را می‌گیرد (`ReqReady[0] = 1`).
   در همین کلاک `Room = 1` است. r1 نسخه‌ی نگه‌داشته دارد و در `PriorityMask` هست، پس برنده است. چون
   `Busy[1] = 1`، `Replay = 1` و آدرس از `LatchedAddress` می‌آید.
4. اگر r0 هم در همین کلاک strobe تازه بفرستد (قانون ۳)، نوبت نمی‌گیرد ولی `Latch` می‌شود و بعد از r1 نوبتش
   می‌رسد.

## ۳. `MC_PortPool`: دو کانال برای همه‌ی هسته‌ها

### ۳-۱. شماره‌گذاری

`MC_PortPool` دو `MC_Port` دارد: `ChannelA` و `ChannelB`. هر کدام `R = 2N` درخواست‌کننده می‌بیند:

- درخواست‌کننده‌ی `2g`: lane L هسته‌ی `g` (`RL`)
- درخواست‌کننده‌ی `2g+1`: lane H هسته‌ی `g` (`RH`)

هسته‌های `0` تا `SPLIT-1` روی کانال A هستند و بقیه روی کانال B، با `SPLIT = (N + 1) / 2`. مثال با
`N = 4`: `SPLIT = 2`، پس هسته‌های 0 و 1 روی A و هسته‌های 2 و 3 روی B. طبق توضیح فایل، نیمه‌های پشت سر هم
ترافیک هر کانال را از نظر فیزیکی نزدیک هم نگه می‌دارند.

parameterها و پیش‌فرض‌ها (پیش‌فرض خود فایل؛ `MC_Top` بعضی را عوض می‌کند، بخش ۴):

- `N = 4`، `AW = 25`، `DW = 66`
- `ANSCHK = 1`: شناختن جواب ادغام‌شده با مقایسه‌ی آدرس (بخش ۳-۵).
- `REQREG = 0`: یک طبقه register روی درخواست‌ها (بخش ۳-۳).
- `XDISPATCH = 0`: هر کانال می‌تواند به هر هسته خدمت کند (بخش ۳-۷).
- `LOOKAHEAD = 0`: تأخیر یک‌کلاکی برای درخواست‌های ادغام‌نشده‌ی lane H (بخش ۳-۶).

### ۳-۲. portها

- از طرف هسته‌ها: `Address_L`، `Read_L`، `Burst_L`، `BurstEnd_L` و جواب `Ready_L`، `Data_L` (و همین‌ها
  با `_H`). هر کدام یک بردار است که همه‌ی هسته‌ها را کنار هم دارد.
- از طرف DRAM: کانال A (`Address_A`، `Read_A`، ...، `Ready_A`، `Data_A`) و کانال B (همین‌ها با `_B`).

</div>

<details>
<summary dir="rtl">کد دقیق portها (خط 66 تا 103 در MC_PortPool.v)</summary>

```verilog
module MC_PortPool
	#(parameter N         = 4,
	  parameter AW        = 25,
	  parameter DW        = 66,
	  parameter ANSCHK    = 1,
	  parameter REQREG    = 0,
	  parameter XDISPATCH = 0,
	  parameter LOOKAHEAD = 0)
	 (input                 Clk,
	  input                 Reset,
	  input      [N*AW-1:0] Address_L,
	  input      [N-1:0]    Read_L,
	  input      [N-1:0]    Burst_L,
	  input      [N-1:0]    BurstEnd_L,
	  output     [N-1:0]    Ready_L,
	  output     [N*DW-1:0] Data_L,
	  input      [N*AW-1:0] Address_H,
	  input      [N-1:0]    Read_H,
	  input      [N-1:0]    Burst_H,
	  input      [N-1:0]    BurstEnd_H,
	  output     [N-1:0]    Ready_H,
	  output     [N*DW-1:0] Data_H,
	  output     [AW-1:0]   Address_A,
	  output                Read_A,
	  output                Burst_A,
	  output                BurstEnd_A,
	  output                FirstWord_A,
	  input                 Ready_A,
	  input      [DW-1:0]   Data_A,
	  output     [AW-1:0]   Address_B,
	  output                Read_B,
	  output                Burst_B,
	  output                BurstEnd_B,
	  output                FirstWord_B,
	  input                 Ready_B,
	  input      [DW-1:0]   Data_B,
	  output     [N-1:0]    Merged
    );
```

</details>

<div dir="rtl">

خروجی `Merged[g]` فقط برای دیدن است: در کلاکی که جواب ادغام‌شده‌ی هسته‌ی `g` می‌رسد، `1` می‌شود.

</div>

<details>
<summary dir="rtl">کد دقیق سیم‌های داخلی (خط 105 تا 136 در MC_PortPool.v)</summary>

```verilog
localparam R = 2*N;                // requesters per channel port (2g = low lane, 2g+1 = high lane)

// the request side as the pool sees it (registered when REQREG = 1)
wire [N*AW-1:0] PoolAddress_L;
wire [N-1:0]    PoolRead_L;
wire [N-1:0]    PoolBurst_L;
wire [N-1:0]    PoolBurstEnd_L;
wire [N*AW-1:0] PoolAddress_H;
wire [N-1:0]    PoolRead_H;
wire [N-1:0]    PoolBurst_H;
wire [N-1:0]    PoolBurstEnd_H;

// per-requester request vectors as each channel port sees them
wire [R*AW-1:0] ReqAddress_A;
wire [R*AW-1:0] ReqAddress_B;
wire [R-1:0]    ReqRead_A;
wire [R-1:0]    ReqRead_B;
wire [R-1:0]    ReqBurst_A;
wire [R-1:0]    ReqBurst_B;
wire [R-1:0]    ReqBurstEnd_A;
wire [R-1:0]    ReqBurstEnd_B;
wire [R-1:0]    ReqReady_A;
wire [R-1:0]    ReqReady_B;
wire [R*DW-1:0] ReqData_A;
wire [R*DW-1:0] ReqData_B;
wire [R-1:0]    Grant_A;
wire [R-1:0]    Grant_B;
wire [AW-1:0]   AnswerAddress_A;
wire [AW-1:0]   AnswerAddress_B;
// XDISPATCH: which requester has a request in flight on which channel
wire [R-1:0]    Owned_A;
wire [R-1:0]    Owned_B;
```

</details>

<div dir="rtl">

### ۳-۳. `REQREG`: یک طبقه register اختیاری

با `REQREG = 1`، آدرس و strobe و `Burst` و `BurstEnd` هر دو lane یک کلاک دیرتر به pool می‌رسند. جواب‌ها
دیر نمی‌شوند. طبق توضیح فایل این کار امن است، چون یک هسته قبل از گرفتن `Ready` دوباره strobe نمی‌فرستد.
همان توضیح می‌گوید این کار در `NC = 8` تعداد کلاک‌ها را 9.4% بیشتر کرد، پس خاموش مانده است.

</div>

<details>
<summary dir="rtl">کد دقیق REQREG (خط 138 تا 203 در MC_PortPool.v)</summary>

```verilog
generate
	if (REQREG != 0) begin : RequestRegister

		reg [N*AW-1:0] Address_L_Q;
		reg [N-1:0]    Read_L_Q;
		reg [N-1:0]    Burst_L_Q;
		reg [N-1:0]    BurstEnd_L_Q;
		reg [N*AW-1:0] Address_H_Q;
		reg [N-1:0]    Read_H_Q;
		reg [N-1:0]    Burst_H_Q;
		reg [N-1:0]    BurstEnd_H_Q;

		always @ (posedge Clk, posedge Reset) begin

		if(Reset) begin
			Address_L_Q  <= {(N*AW){1'b0}};
			Read_L_Q     <= {N{1'b0}};
			Burst_L_Q    <= {N{1'b0}};
			BurstEnd_L_Q <= {N{1'b0}};
		end
		else begin
			Address_L_Q  <= Address_L;
			Read_L_Q     <= Read_L;
			Burst_L_Q    <= Burst_L;
			BurstEnd_L_Q <= BurstEnd_L;
		end

		end

		always @ (posedge Clk, posedge Reset) begin

		if(Reset) begin
			Address_H_Q  <= {(N*AW){1'b0}};
			Read_H_Q     <= {N{1'b0}};
			Burst_H_Q    <= {N{1'b0}};
			BurstEnd_H_Q <= {N{1'b0}};
		end
		else begin
			Address_H_Q  <= Address_H;
			Read_H_Q     <= Read_H;
			Burst_H_Q    <= Burst_H;
			BurstEnd_H_Q <= BurstEnd_H;
		end

		end

		assign PoolAddress_L  = Address_L_Q;
		assign PoolRead_L     = Read_L_Q;
		assign PoolBurst_L    = Burst_L_Q;
		assign PoolBurstEnd_L = BurstEnd_L_Q;
		assign PoolAddress_H  = Address_H_Q;
		assign PoolRead_H     = Read_H_Q;
		assign PoolBurst_H    = Burst_H_Q;
		assign PoolBurstEnd_H = BurstEnd_H_Q;
	end
	else begin : NoRequestRegister
		assign PoolAddress_L  = Address_L;
		assign PoolRead_L     = Read_L;
		assign PoolBurst_L    = Burst_L;
		assign PoolBurstEnd_L = BurstEnd_L;
		assign PoolAddress_H  = Address_H;
		assign PoolRead_H     = Read_H;
		assign PoolBurst_H    = Burst_H;
		assign PoolBurstEnd_H = BurstEnd_H;
	end
endgenerate
```

</details>

<div dir="rtl">

### ۳-۴. ادغام (merge): یک بار بپرس، به هر دو بده

گاهی lane L و lane H یک هسته در **همان کلاک** همان آدرس را می‌خواهند. چون هر دو lane یک هسته روی **یک**
کانال‌اند، pool فقط درخواست lane L را می‌فرستد و جوابش را به هر دو lane می‌دهد.

مثل دو هم‌اتاقی که هر دو یک کتاب را از کتابخانه می‌خواهند. یکی می‌رود، کتاب را می‌گیرد و هر دو از همان
نسخه استفاده می‌کنند.

شرط ادغام (`Same`): هر دو lane strobe دارند، آدرس برابر، `Burst` برابر و `BurstEnd` برابر.

یک burst در این رابط یعنی یک strobe **برای هر کلمه**، و هر کلمه `Ready` خودش را دارد. `BurstEnd` پایان
یک گروه هشت‌کلمه‌ای است، نه پایان کل انتقال. پس کلمه‌های burst هم مثل بقیه ادغام می‌شوند.

![merge](fig/MC_Port/fig_merge.svg)

</div>

<details>
<summary dir="rtl">کد دقیق شروع هر هسته و Same (خط 207 تا 239 در MC_PortPool.v)</summary>

```verilog
	for (gi = 0; gi < N; gi = gi + 1) begin : Cores

		localparam integer RL    = 2*gi;        // low lane requester
		localparam integer RH    = 2*gi + 1;    // high lane requester
		localparam integer SPLIT = (N + 1) / 2; // first core on channel B
		localparam integer ONA   = (gi < SPLIT) ? 1 : 0;
		localparam integer CHK   = (ANSCHK != 0) ? 1 : 0;

		reg           FromB_L;          // the lane's last answer came from channel B
		reg           FromB_H;
		reg           MergePending;     // the high lane is folded into the low lane's request
		reg  [AW-1:0] MergeAddress;
		reg           MergeValid;       // MergeData holds the high lane's word
		reg  [DW-1:0] MergeData;

		wire          Same;
		wire          LaneReady_L;
		wire          LaneReady_H;
		wire [DW-1:0] LaneData_L;
		wire [DW-1:0] LaneData_H;
		wire [AW-1:0] AnswerAddress;
		wire          MergeDone;        // the merged answer lands this edge
		wire          Accept;
		wire          Offer_H;
		wire          OfferRead_H;      // the high lane's request as the ports see it
		wire [AW-1:0] OfferAddress_H;
		wire          OfferBurst_H;
		wire          OfferBurstEnd_H;

		assign Same = PoolRead_L[gi] & PoolRead_H[gi]
		            & (PoolAddress_L[gi*AW +: AW] == PoolAddress_H[gi*AW +: AW])
		            & (PoolBurst_L[gi]    == PoolBurst_H[gi])
		            & (PoolBurstEnd_L[gi] == PoolBurstEnd_H[gi]);
```

</details>

<div dir="rtl">

جواب هر lane از کجا می‌آید؟ بدون `XDISPATCH` ساده است: از کانال خانه‌ی هسته (`ONA`). با `XDISPATCH` از
هر کانالی که `Ready` داد، و اگر هیچ‌کدام، از کانالی که آخرین بار جواب داد (`FromB`).

</div>

<details>
<summary dir="rtl">کد دقیق منبع جواب هر lane (خط 241 تا 257 در MC_PortPool.v)</summary>

```verilog
		// where this core's answers come from (XDISPATCH: either channel, never both)
		assign LaneReady_L = (XDISPATCH != 0) ? (ReqReady_A[RL] | ReqReady_B[RL])
		                   : (ONA ? ReqReady_A[RL] : ReqReady_B[RL]);
		assign LaneReady_H = (XDISPATCH != 0) ? (ReqReady_A[RH] | ReqReady_B[RH])
		                   : (ONA ? ReqReady_A[RH] : ReqReady_B[RH]);
		assign LaneData_L  = (XDISPATCH != 0)
		                   ? (ReqReady_A[RL] ? ReqData_A[RL*DW +: DW]
		                    : ReqReady_B[RL] ? ReqData_B[RL*DW +: DW]
		                    : FromB_L        ? ReqData_B[RL*DW +: DW] : ReqData_A[RL*DW +: DW])
		                   : (ONA ? ReqData_A[RL*DW +: DW] : ReqData_B[RL*DW +: DW]);
		assign LaneData_H  = (XDISPATCH != 0)
		                   ? (ReqReady_A[RH] ? ReqData_A[RH*DW +: DW]
		                    : ReqReady_B[RH] ? ReqData_B[RH*DW +: DW]
		                    : FromB_H        ? ReqData_B[RH*DW +: DW] : ReqData_A[RH*DW +: DW])
		                   : (ONA ? ReqData_A[RH*DW +: DW] : ReqData_B[RH*DW +: DW]);
		assign AnswerAddress = (XDISPATCH != 0) ? (ReqReady_B[RL] ? AnswerAddress_B : AnswerAddress_A)
		                     : (ONA ? AnswerAddress_A : AnswerAddress_B);
```

</details>

<div dir="rtl">

سه سیگنال ادغام را می‌گردانند:

- `MergeDone`: یک ادغام منتظر است، lane L جواب گرفت، و (اگر `ANSCHK` روشن است) آدرس جواب همان آدرس
  ادغام است.
- `Accept`: یک جفت تازه پذیرفته می‌شود: `Same` است و یا ادغامی منتظر نیست، یا همین الان تمام شد. حالت
  دوم مهم است. lane ها هم‌قدم‌اند و controller یک Mealy machine است، پس جفت بعدی در همان کلاکی می‌رسد که
  جواب قبلی می‌رسد. اگر `Accept` آن‌جا رد کند، lane H برای همیشه منتظر می‌ماند (توضیح فایل: BACK-TO-BACK
  MERGES).
- `Offer_H`: strobe lane H به portها داده می‌شود، **مگر** این‌که الان ادغام شده باشد یا منتظر یک ادغام
  باشد.

نکته: کد نمی‌پرسد «آیا strobe lane L نوبت گرفت؟». هر دو lane روی یک port هستند و این سؤال یک حلقه‌ی
ترکیبی (combinational loop) می‌ساخت. لازم هم نیست، چون strobe بی‌نوبت نگه داشته و دوباره فرستاده می‌شود،
هرگز گم نمی‌شود.

</div>

<details>
<summary dir="rtl">کد دقیق MergeDone و Accept و Offer_H (خط 259 تا 264 در MC_PortPool.v)</summary>

```verilog
		assign MergeDone = MergePending & LaneReady_L & ((CHK == 0) | (AnswerAddress == MergeAddress));
		// BACK-TO-BACK MERGES: a new pair is accepted on the edge the last one completes
		assign Accept    = Same & (~MergePending | MergeDone);
		// the high lane is withheld while its word is fetched for it, but not on
		// the edge that fetch completes
		assign Offer_H   = PoolRead_H[gi] & ~(Accept | (MergePending & ~MergeDone));
```

</details>

<div dir="rtl">

`FromB_L` و `FromB_H` یادشان می‌ماند آخرین جواب هر lane از کانال B آمد یا A.

</div>

<details>
<summary dir="rtl">کد دقیق FromB (خط 266 تا 290 در MC_PortPool.v)</summary>

```verilog
		always @ (posedge Clk, posedge Reset) begin

		if(Reset)
			FromB_L <= 1'b0;
		else if(ReqReady_B[RL])
			FromB_L <= 1'b1;
		else if(ReqReady_A[RL])
			FromB_L <= 1'b0;
		else
			FromB_L <= FromB_L;

		end

		always @ (posedge Clk, posedge Reset) begin

		if(Reset)
			FromB_H <= 1'b0;
		else if(ReqReady_B[RH])
			FromB_H <= 1'b1;
		else if(ReqReady_A[RH])
			FromB_H <= 1'b0;
		else
			FromB_H <= FromB_H;

		end
```

</details>

<div dir="rtl">

چهار register ادغام:

- `MergePending`: lane H در درخواست lane L «تا شده» (folded) و منتظر است.
- `MergeAddress`: آدرس آن درخواست.
- `MergeValid` و `MergeData`: کلمه‌ی lane H بعد از رسیدن نگه داشته می‌شود، چون GEMA داده را بعد از لبه
  در BRAM می‌نویسد. تا `Ready` بعدیِ خود lane H می‌ماند.

</div>

<details>
<summary dir="rtl">کد دقیق registerهای ادغام (خط 292 تا 338 در MC_PortPool.v)</summary>

```verilog
		always @ (posedge Clk, posedge Reset) begin

		if(Reset)
			MergePending <= 1'b0;
		else if(Accept)
			MergePending <= 1'b1;
		else if(MergeDone)
			MergePending <= 1'b0;
		else
			MergePending <= MergePending;

		end

		always @ (posedge Clk, posedge Reset) begin

		if(Reset)
			MergeAddress <= {AW{1'b0}};
		else if(Accept)
			MergeAddress <= PoolAddress_L[gi*AW +: AW];
		else
			MergeAddress <= MergeAddress;

		end

		always @ (posedge Clk, posedge Reset) begin

		if(Reset)
			MergeValid <= 1'b0;
		else if(MergeDone)
			MergeValid <= 1'b1;
		else if(LaneReady_H)
			MergeValid <= 1'b0;
		else
			MergeValid <= MergeValid;

		end

		always @ (posedge Clk, posedge Reset) begin

		if(Reset)
			MergeData <= {DW{1'b0}};
		else if(MergeDone)
			MergeData <= LaneData_L;
		else
			MergeData <= MergeData;

		end
```

</details>

<div dir="rtl">

### ۳-۵. `ANSCHK`: جواب ادغام را چطور بشناسیم؟

- `ANSCHK = 1`: آدرس جوابی که رسید (`AnswerAddress` از `MC_Port`) با `MergeAddress` مقایسه می‌شود.
- `ANSCHK = 0`: به `Ready` همان درخواست‌کننده اعتماد می‌شود. طبق توضیح فایل این هم درست است (هر
  درخواست‌کننده فقط یک درخواست در راه دارد) و یک mux پهن و یک مقایسه را از طولانی‌ترین مسیر برمی‌دارد.

### ۳-۶. `LOOKAHEAD`: نگاه یک‌کلاکی جلوتر

بدون `LOOKAHEAD`، مقایسه‌ی `Same` مستقیم به نوبت‌دهی می‌رسد و مسیر ترکیبی طولانی می‌شود. با
`LOOKAHEAD = 1`، تصمیم ادغام فقط چند register را پر می‌کند. strobe ادغام‌نشده‌ی lane H **یک کلاک بعد** از
این registerها به portها داده می‌شود. هزینه: یک کلاک برای هر درخواست ادغام‌نشده‌ی lane H. جفت‌های ادغام‌شده
هزینه‌ای ندارند.

</div>

<details>
<summary dir="rtl">کد دقیق LookAhead (خط 340 تا 388 در MC_PortPool.v)</summary>

```verilog
		if (LOOKAHEAD != 0) begin : LookAhead

			// the fold decision only loads registers; an unfolded high-lane
			// strobe is offered one cycle later from here
			reg          LookRead_H;
			reg [AW-1:0] LookAddress_H;
			reg          LookBurst_H;
			reg          LookBurstEnd_H;

			always @ (posedge Clk, posedge Reset) begin

			if(Reset)
				LookRead_H <= 1'b0;
			else
				LookRead_H <= Offer_H;

			end

			always @ (posedge Clk, posedge Reset) begin

			if(Reset) begin
				LookAddress_H  <= {AW{1'b0}};
				LookBurst_H    <= 1'b0;
				LookBurstEnd_H <= 1'b0;
			end
			else if(PoolRead_H[gi]) begin
				LookAddress_H  <= PoolAddress_H[gi*AW +: AW];
				LookBurst_H    <= PoolBurst_H[gi];
				LookBurstEnd_H <= PoolBurstEnd_H[gi];
			end
			else begin
				LookAddress_H  <= LookAddress_H;
				LookBurst_H    <= LookBurst_H;
				LookBurstEnd_H <= LookBurstEnd_H;
			end

			end

			assign OfferRead_H     = LookRead_H;
			assign OfferAddress_H  = LookAddress_H;
			assign OfferBurst_H    = LookBurst_H;
			assign OfferBurstEnd_H = LookBurstEnd_H;
		end
		else begin : NoLookAhead
			assign OfferRead_H     = Offer_H;
			assign OfferAddress_H  = PoolAddress_H[gi*AW +: AW];
			assign OfferBurst_H    = PoolBurst_H[gi];
			assign OfferBurstEnd_H = PoolBurstEnd_H[gi];
		end
```

</details>

<div dir="rtl">

### ۳-۷. سیاست پخش: ثابت یا متقاطع (`XDISPATCH`)

**`XDISPATCH = 0` (StaticSplit):** هر هسته فقط کانال خانه‌اش را دارد. strobe روی کانال دیگر همیشه `0`
است.

</div>

<details>
<summary dir="rtl">کد دقیق StaticSplit (خط 630 تا 651 در MC_PortPool.v)</summary>

```verilog
		else begin : StaticSplit
			assign Owned_A[RL] = 1'b0;
			assign Owned_B[RL] = 1'b0;
			assign Owned_A[RH] = 1'b0;
			assign Owned_B[RH] = 1'b0;
			assign ReqRead_A[RL] = ONA ? PoolRead_L[gi] : 1'b0;
			assign ReqRead_B[RL] = ONA ? 1'b0 : PoolRead_L[gi];
			assign ReqRead_A[RH] = ONA ? OfferRead_H : 1'b0;
			assign ReqRead_B[RH] = ONA ? 1'b0 : OfferRead_H;
			assign ReqAddress_A[RL*AW +: AW] = PoolAddress_L[gi*AW +: AW];
			assign ReqAddress_B[RL*AW +: AW] = PoolAddress_L[gi*AW +: AW];
			assign ReqAddress_A[RH*AW +: AW] = OfferAddress_H;
			assign ReqAddress_B[RH*AW +: AW] = OfferAddress_H;
			assign ReqBurst_A[RL]    = PoolBurst_L[gi];
			assign ReqBurst_B[RL]    = PoolBurst_L[gi];
			assign ReqBurst_A[RH]    = OfferBurst_H;
			assign ReqBurst_B[RH]    = OfferBurst_H;
			assign ReqBurstEnd_A[RL] = PoolBurstEnd_L[gi];
			assign ReqBurstEnd_B[RL] = PoolBurstEnd_L[gi];
			assign ReqBurstEnd_A[RH] = OfferBurstEnd_H;
			assign ReqBurstEnd_B[RH] = OfferBurstEnd_H;
		end
```

</details>

<div dir="rtl">

**`XDISPATCH = 1` (CrossDispatch):** هر کانالی می‌تواند به هر هسته خدمت کند. قانون‌ها:

1. **اول خانه:** strobe تازه به کانال خانه می‌رود.
2. **دزدیدن دیر:** اگر خانه در همان کلاک نوبت نداد، یک کلاک بعد یک نسخه از register (`Steal*`) به کانال
   دیگر داده می‌شود.
3. **فقط یک بار:** کانال A اول نوبت می‌دهد. کانال B از برنده‌ی A و از هر چه A در دست دارد دوری می‌کند.
   A هم از چیزی که B در دست دارد دوری می‌کند. نسخه‌ی نگه‌داشته در port بازنده لغو می‌شود (`Cancel`). پس یک
   درخواست دقیقاً یک بار به DRAM می‌رسد.
4. **مالکیت (`Own*`):** با نوبت گرفتن یک می‌شود، با جواب صفر.
5. **وابستگی گروه burst (`Group*`):** بعد از نوبتی با `BurstEnd = 0`، کلمه‌های بعدیِ `Burst = 1` فقط به
   همان کانال می‌روند، تا کلمه‌ای با `BurstEnd = 1` نوبت بگیرد. lane H که در lane L تا شده، کانال او را به
   ارث می‌برد (`Inherit_H`).

![dispatch](fig/MC_Port/fig_dispatch.svg)

</div>

<details>
<summary dir="rtl">کد دقیق سیگنال‌های CrossDispatch (خط 390 تا 446 در MC_PortPool.v)</summary>

```verilog
		if (XDISPATCH != 0) begin : CrossDispatch

			reg          OwnA_L;            // in flight on channel A / B
			reg          OwnB_L;
			reg          OwnA_H;
			reg          OwnB_H;
			reg          GroupOpen_L;       // a burst group is open ...
			reg          GroupOnB_L;        // ... on channel B (else A)
			reg          GroupOpen_H;
			reg          GroupOnB_H;
			reg          StealRead_L;       // the late copy offered to the non-home channel
			reg [AW-1:0] StealAddress_L;
			reg          StealBurst_L;
			reg          StealBurstEnd_L;
			reg          StealRead_H;
			reg [AW-1:0] StealAddress_H;
			reg          StealBurst_H;
			reg          StealBurstEnd_H;

			wire         GrantA_L;
			wire         GrantB_L;
			wire         GrantA_H;
			wire         GrantB_H;
			wire         Inherit_H;
			wire         Bound_L;
			wire         Bound_H;
			wire         HomeGrant_L;
			wire         HomeGrant_H;
			wire         ToA_L;
			wire         ToB_L;
			wire         ToA_H;
			wire         ToB_H;
			wire         StealToA_L;
			wire         StealToB_L;
			wire         StealToA_H;
			wire         StealToB_H;

			assign GrantA_L    = Grant_A[RL];
			assign GrantB_L    = Grant_B[RL];
			assign GrantA_H    = Grant_A[RH];
			assign GrantB_H    = Grant_B[RH];
			// the low lane's grant of a strobe the high lane was folded into:
			// the high lane's group continues on that channel
			assign Inherit_H   = (Accept | (MergePending & ~MergeDone)) & (GrantA_L | GrantB_L);
			// a Burst = 1 word of an open group may go only where its group is
			assign Bound_L     = PoolBurst_L[gi] & GroupOpen_L;
			assign Bound_H     = OfferBurst_H    & GroupOpen_H;
			assign HomeGrant_L = ONA ? GrantA_L : GrantB_L;
			assign HomeGrant_H = ONA ? GrantA_H : GrantB_H;
			assign ToA_L       = Bound_L ? ~GroupOnB_L : (ONA != 0);
			assign ToB_L       = Bound_L ?  GroupOnB_L : (ONA == 0);
			assign ToA_H       = Bound_H ? ~GroupOnB_H : (ONA != 0);
			assign ToB_H       = Bound_H ?  GroupOnB_H : (ONA == 0);
			assign StealToA_L  = StealRead_L & (ONA == 0);
			assign StealToB_L  = StealRead_L & (ONA != 0);
			assign StealToA_H  = StealRead_H & (ONA == 0);
			assign StealToB_H  = StealRead_H & (ONA != 0);
```

</details>

<div dir="rtl">

registerهای مالکیت:

</div>

<details>
<summary dir="rtl">کد دقیق OwnA و OwnB (خط 448 تا 498 در MC_PortPool.v)</summary>

```verilog
			always @ (posedge Clk, posedge Reset) begin

			if(Reset)
				OwnA_L <= 1'b0;
			else if(GrantA_L)
				OwnA_L <= 1'b1;
			else if(ReqReady_A[RL])
				OwnA_L <= 1'b0;
			else
				OwnA_L <= OwnA_L;

			end

			always @ (posedge Clk, posedge Reset) begin

			if(Reset)
				OwnB_L <= 1'b0;
			else if(GrantB_L)
				OwnB_L <= 1'b1;
			else if(ReqReady_B[RL])
				OwnB_L <= 1'b0;
			else
				OwnB_L <= OwnB_L;

			end

			always @ (posedge Clk, posedge Reset) begin

			if(Reset)
				OwnA_H <= 1'b0;
			else if(GrantA_H)
				OwnA_H <= 1'b1;
			else if(ReqReady_A[RH])
				OwnA_H <= 1'b0;
			else
				OwnA_H <= OwnA_H;

			end

			always @ (posedge Clk, posedge Reset) begin

			if(Reset)
				OwnB_H <= 1'b0;
			else if(GrantB_H)
				OwnB_H <= 1'b1;
			else if(ReqReady_B[RH])
				OwnB_H <= 1'b0;
			else
				OwnB_H <= OwnB_H;

			end
```

</details>

<div dir="rtl">

registerهای گروه burst:

</div>

<details>
<summary dir="rtl">کد دقیق GroupOpen و GroupOnB (خط 500 تا 544 در MC_PortPool.v)</summary>

```verilog
			always @ (posedge Clk, posedge Reset) begin

			if(Reset) begin
				GroupOpen_L <= 1'b0;
				GroupOnB_L  <= 1'b0;
			end
			else if(GrantA_L) begin
				GroupOpen_L <= ~BurstEnd_A;
				GroupOnB_L  <= 1'b0;
			end
			else if(GrantB_L) begin
				GroupOpen_L <= ~BurstEnd_B;
				GroupOnB_L  <= 1'b1;
			end
			else begin
				GroupOpen_L <= GroupOpen_L;
				GroupOnB_L  <= GroupOnB_L;
			end

			end

			always @ (posedge Clk, posedge Reset) begin

			if(Reset) begin
				GroupOpen_H <= 1'b0;
				GroupOnB_H  <= 1'b0;
			end
			else if(GrantA_H) begin
				GroupOpen_H <= ~BurstEnd_A;
				GroupOnB_H  <= 1'b0;
			end
			else if(GrantB_H) begin
				GroupOpen_H <= ~BurstEnd_B;
				GroupOnB_H  <= 1'b1;
			end
			else if(Inherit_H) begin
				GroupOpen_H <= ~(GrantA_L ? BurstEnd_A : BurstEnd_B);
				GroupOnB_H  <= GrantB_L;
			end
			else begin
				GroupOpen_H <= GroupOpen_H;
				GroupOnB_H  <= GroupOnB_H;
			end

			end
```

</details>

<div dir="rtl">

registerهای «دزدیدن دیر»: `StealRead` فقط وقتی `1` می‌شود که strobe آزاد باشد (به گروهی بسته نباشد) و
خانه در همان کلاک نوبت نداده باشد.

</div>

<details>
<summary dir="rtl">کد دقیق Steal (خط 546 تا 604 در MC_PortPool.v)</summary>

```verilog
			// steal offer: a free (not group-bound) strobe that its home
			// channel did not grant on its own edge
			always @ (posedge Clk, posedge Reset) begin

			if(Reset)
				StealRead_L <= 1'b0;
			else
				StealRead_L <= PoolRead_L[gi] & ~Bound_L & ~HomeGrant_L;

			end

			always @ (posedge Clk, posedge Reset) begin

			if(Reset)
				StealRead_H <= 1'b0;
			else
				StealRead_H <= OfferRead_H & ~Bound_H & ~HomeGrant_H;

			end

			always @ (posedge Clk, posedge Reset) begin

			if(Reset) begin
				StealAddress_L  <= {AW{1'b0}};
				StealBurst_L    <= 1'b0;
				StealBurstEnd_L <= 1'b0;
			end
			else if(PoolRead_L[gi]) begin
				StealAddress_L  <= PoolAddress_L[gi*AW +: AW];
				StealBurst_L    <= PoolBurst_L[gi];
				StealBurstEnd_L <= PoolBurstEnd_L[gi];
			end
			else begin
				StealAddress_L  <= StealAddress_L;
				StealBurst_L    <= StealBurst_L;
				StealBurstEnd_L <= StealBurstEnd_L;
			end

			end

			always @ (posedge Clk, posedge Reset) begin

			if(Reset) begin
				StealAddress_H  <= {AW{1'b0}};
				StealBurst_H    <= 1'b0;
				StealBurstEnd_H <= 1'b0;
			end
			else if(OfferRead_H) begin
				StealAddress_H  <= OfferAddress_H;
				StealBurst_H    <= OfferBurst_H;
				StealBurstEnd_H <= OfferBurstEnd_H;
			end
			else begin
				StealAddress_H  <= StealAddress_H;
				StealBurst_H    <= StealBurst_H;
				StealBurstEnd_H <= StealBurstEnd_H;
			end

			end
```

</details>

<div dir="rtl">

و در آخر، چه چیزی به هر کانال می‌رسد: strobe زنده به کانال گروهش (اگر بسته است) یا به خانه؛ نسخه‌ی دیر به
کانال غیرخانه.

</div>

<details>
<summary dir="rtl">کد دقیق درخواست‌ها رو به دو کانال (خط 606 تا 629 در MC_PortPool.v)</summary>

```verilog
			assign Owned_A[RL] = OwnA_L;
			assign Owned_B[RL] = OwnB_L;
			assign Owned_A[RH] = OwnA_H;
			assign Owned_B[RH] = OwnB_H;

			// live strobe: to its group's channel if bound, otherwise home;
			// the late copy: to the non-home channel
			assign ReqRead_A[RL] = (PoolRead_L[gi] & ToA_L) | StealToA_L;
			assign ReqRead_B[RL] = (PoolRead_L[gi] & ToB_L) | StealToB_L;
			assign ReqRead_A[RH] = (OfferRead_H    & ToA_H) | StealToA_H;
			assign ReqRead_B[RH] = (OfferRead_H    & ToB_H) | StealToB_H;
			assign ReqAddress_A[RL*AW +: AW] = StealToA_L ? StealAddress_L : PoolAddress_L[gi*AW +: AW];
			assign ReqAddress_B[RL*AW +: AW] = StealToB_L ? StealAddress_L : PoolAddress_L[gi*AW +: AW];
			assign ReqAddress_A[RH*AW +: AW] = StealToA_H ? StealAddress_H : OfferAddress_H;
			assign ReqAddress_B[RH*AW +: AW] = StealToB_H ? StealAddress_H : OfferAddress_H;
			assign ReqBurst_A[RL]    = StealToA_L ? StealBurst_L    : PoolBurst_L[gi];
			assign ReqBurst_B[RL]    = StealToB_L ? StealBurst_L    : PoolBurst_L[gi];
			assign ReqBurst_A[RH]    = StealToA_H ? StealBurst_H    : OfferBurst_H;
			assign ReqBurst_B[RH]    = StealToB_H ? StealBurst_H    : OfferBurst_H;
			assign ReqBurstEnd_A[RL] = StealToA_L ? StealBurstEnd_L : PoolBurstEnd_L[gi];
			assign ReqBurstEnd_B[RL] = StealToB_L ? StealBurstEnd_L : PoolBurstEnd_L[gi];
			assign ReqBurstEnd_A[RH] = StealToA_H ? StealBurstEnd_H : OfferBurstEnd_H;
			assign ReqBurstEnd_B[RH] = StealToB_H ? StealBurstEnd_H : OfferBurstEnd_H;
		end
```

</details>

<div dir="rtl">

### ۳-۸. خروجی رو به هسته‌ها

- `Ready_L` و `Data_L`: مستقیم از lane L.
- `Ready_H`: اگر ادغامی منتظر است، `MergeDone`؛ وگرنه `Ready` خود lane H.
- `Data_H`: در کلاک رسیدن ادغام، داده‌ی lane L؛ بعد از آن `MergeData` تا `Ready` بعدی خود lane H؛ در بقیه‌ی
  وقت‌ها داده‌ی خود lane H.

</div>

<details>
<summary dir="rtl">کد دقیق خروجی‌ها (خط 653 تا 664 در MC_PortPool.v)</summary>

```verilog
		assign Ready_L[gi]           = LaneReady_L;
		assign Data_L[gi*DW +: DW]   = LaneData_L;
		assign Ready_H[gi]           = MergePending ? MergeDone : LaneReady_H;
		// the merged word only on the edge it lands, then the held copy until
		// the high lane's own next Ready
		assign Data_H[gi*DW +: DW]   = MergeDone                   ? LaneData_L
		                             : (MergeValid & ~LaneReady_H) ? MergeData
		                                                           : LaneData_H;
		assign Merged[gi]            = MergeDone;

	end
endgenerate
```

</details>

<div dir="rtl">

### ۳-۹. دو `MC_Port`

هر دو port با `N = R` (یعنی `2N`) درخواست‌کننده ساخته می‌شوند. `EXCLUDE` همان `XDISPATCH` است.

- `ChannelA`: با `XDISPATCH`، از `Owned_B` (چیزی که B در دست دارد) دوری می‌کند.
- `ChannelB`: با `XDISPATCH`، از `Grant_A | Owned_A` دوری می‌کند.
- `ReqFirstWord` همیشه `0` است.

</div>

<details>
<summary dir="rtl">کد دقیق دو MC_Port (خط 666 تا 712 در MC_PortPool.v)</summary>

```verilog
// channel A arbitrates first and only avoids what channel B owns
MC_Port #(.N(R), .AW(AW), .DW(DW), .EXCLUDE(XDISPATCH)) ChannelA
	(.Clk(Clk),
	 .Reset(Reset),
	 .ReqAddress(ReqAddress_A),
	 .ReqRead(ReqRead_A),
	 .ReqBurst(ReqBurst_A),
	 .ReqBurstEnd(ReqBurstEnd_A),
	 .ReqFirstWord({R{1'b0}}),
	 .ReqReady(ReqReady_A),
	 .ReqData(ReqData_A),
	 .MemAddress(Address_A),
	 .MemRead(Read_A),
	 .MemBurst(Burst_A),
	 .MemBurstEnd(BurstEnd_A),
	 .MemFirstWord(FirstWord_A),
	 .MemReady(Ready_A),
	 .MemData(Data_A),
	 .Deferred(),
	 .PeerGrant((XDISPATCH != 0) ? Owned_B : {R{1'b0}}),
	 .Grant(Grant_A),
	 .AnswerAddress(AnswerAddress_A));

// channel B avoids channel A's grant this edge and whatever channel A owns
MC_Port #(.N(R), .AW(AW), .DW(DW), .EXCLUDE(XDISPATCH)) ChannelB
	(.Clk(Clk),
	 .Reset(Reset),
	 .ReqAddress(ReqAddress_B),
	 .ReqRead(ReqRead_B),
	 .ReqBurst(ReqBurst_B),
	 .ReqBurstEnd(ReqBurstEnd_B),
	 .ReqFirstWord({R{1'b0}}),
	 .ReqReady(ReqReady_B),
	 .ReqData(ReqData_B),
	 .MemAddress(Address_B),
	 .MemRead(Read_B),
	 .MemBurst(Burst_B),
	 .MemBurstEnd(BurstEnd_B),
	 .MemFirstWord(FirstWord_B),
	 .MemReady(Ready_B),
	 .MemData(Data_B),
	 .Deferred(),
	 .PeerGrant((XDISPATCH != 0) ? (Grant_A | Owned_A) : {R{1'b0}}),
	 .Grant(Grant_B),
	 .AnswerAddress(AnswerAddress_B));

endmodule
```

</details>

<div dir="rtl">

## ۴. اتصال به `MC_Top`

`MC_Top` سه port برای DRAM می‌سازد.

**دو `MC_Port` برای جریان index (TI):** یکی برای lane L (`Port_TI_L`) و یکی برای lane H (`Port_TI_H`). هر
کدام `N = NC` درخواست‌کننده دارد، یعنی همان lane از همه‌ی هسته‌ها. `AW = DW = MIW`. این جریان burst ندارد:
`ReqBurst` همیشه `0` و `ReqBurstEnd` همیشه `1` است.

</div>

<details>
<summary dir="rtl">کد دقیق دو port جریان TI (خط 1056 تا 1110 در MC_Top.v)</summary>

```verilog
// The external memory ports take each core's strobes per request and route the
// answers back by issue order. The index (TI) streams: one port per lane.
MC_Port
	#(.N  (NC),
	  .AW (MIW),
	  .DW (MIW))
	  Port_TI_L
	 (.Clk           (Clk),
	  .Reset         (Reset),
	  .ReqAddress    (TIAddressReg_L_v),
	  .ReqRead       (ReadTI_L_v),
	  .ReqBurst      ({NC{1'b0}}),
	  .ReqBurstEnd   ({NC{1'b1}}),
	  .ReqFirstWord  ({NC{1'b0}}),
	  .ReqReady      (TIReady_L_v),
	  .ReqData       (TransformedIndex_L_v),
	  .MemAddress    (TIAddress_L),
	  .MemRead       (TIRead_L),
	  .MemBurst      (),
	  .MemBurstEnd   (),
	  .MemFirstWord  (),
	  .MemReady      (TIReady_L),
	  .MemData       (TIData_L),
	  .Deferred      (),
	  .PeerGrant     ({NC{1'b0}}),
	  .Grant         (),
	  .AnswerAddress ()
    );

MC_Port
	#(.N  (NC),
	  .AW (MIW),
	  .DW (MIW))
	  Port_TI_H
	 (.Clk           (Clk),
	  .Reset         (Reset),
	  .ReqAddress    (TIAddressReg_H_v),
	  .ReqRead       (ReadTI_H_v),
	  .ReqBurst      ({NC{1'b0}}),
	  .ReqBurstEnd   ({NC{1'b1}}),
	  .ReqFirstWord  ({NC{1'b0}}),
	  .ReqReady      (TIReady_H_v),
	  .ReqData       (TransformedIndex_H_v),
	  .MemAddress    (TIAddress_H),
	  .MemRead       (TIRead_H),
	  .MemBurst      (),
	  .MemBurstEnd   (),
	  .MemFirstWord  (),
	  .MemReady      (TIReady_H),
	  .MemData       (TIData_H),
	  .Deferred      (),
	  .PeerGrant     ({NC{1'b0}}),
	  .Grant         (),
	  .AnswerAddress ()
    );
```

</details>

<div dir="rtl">

**یک `MC_PortPool` برای جریان genome:**

- `AW = MIW + 1` و `DW = ADW`.
- کانال A به pinهای `_L` بیرون وصل است (`GenomeAddress_L`، `GenomeRead_L`، `Burst_L`، ...).
- کانال B به pinهای `_H` (`GenomeAddress_H`، `GenomeRead_H`، `Burst_H`، ...).
- `XDISPATCH = POOL - 1`، `ANSCHK = POOLANSCHK`، `REQREG = POOLREG`، `LOOKAHEAD = POOLLOOKAHEAD`.

پیش‌فرض‌های `MC_Top`:

| parameter در `MC_Top` | پیش‌فرض | یعنی در pool |
|---|---|---|
| `POOL` | `1` | `XDISPATCH = 0`: تقسیم ثابت |
| `POOLANSCHK` | `1` | `ANSCHK = 1`: مقایسه‌ی آدرس |
| `POOLREG` | `0` | `REQREG = 0`: بدون register |
| `POOLLOOKAHEAD` | `1` | `LOOKAHEAD = 1`: روشن |

توجه: پیش‌فرض خود `MC_PortPool` برای `LOOKAHEAD` صفر است، ولی `MC_Top` آن را `1` می‌دهد.

طبق توضیح خود `MC_Top`، پشت هر کانال همان مدل memory است و memory عوض نمی‌شود. همان توضیح می‌گوید در
`NC = 4` و `L = 1024`، حالت قدیمی «یک port برای هر lane» (`POOL = 0` قدیمی) 55,919 کلاک گرفت، در برابر
49,556 کلاک با pool. اندازه‌گیری FGEMA در `NC = 4`، `L = 1024` و 500 read همان 49,556 کلاک است و جواب هر
500 read با GEMA یکی است (500/500).

</div>

<details>
<summary dir="rtl">کد دقیق MC_PortPool در MC_Top (خط 1112 تا 1156 در MC_Top.v)</summary>

```verilog
// The genome streams (WORK-POOL-01). POOL=1: cores 0 .. (NC+1)/2-1 use channel A,
// the rest channel B, both lanes of a core on the same one, so a word both lanes
// ask for in the same cycle is fetched once. POOL=2: a request goes to its home
// channel first and, if not taken on its edge, to the other one. The memory does
// not change: two channels, the same block behind each. Measured at NC=4, L=1024:
// one port per lane (old POOL=0) 55,919 clocks against 49,556.
MC_PortPool
	#(.N         (NC),
	  .AW        (MIW+1),
	  .DW        (ADW),
	  .ANSCHK    (POOLANSCHK),
	  .REQREG    (POOLREG),
	  .XDISPATCH (POOL - 1),
	  .LOOKAHEAD (POOLLOOKAHEAD))
	  Pool
	 (.Clk         (Clk),
	  .Reset       (Reset),
	  .Address_L   (Address_L_v),
	  .Read_L      (Read_L_v),
	  .Burst_L     (Burst_L_v),
	  .BurstEnd_L  (BurstEnd_L_v),
	  .Ready_L     (Ready_L_v),
	  .Data_L      (MemData_L_v),
	  .Address_H   (Address_H_v),
	  .Read_H      (Read_H_v),
	  .Burst_H     (Burst_H_v),
	  .BurstEnd_H  (BurstEnd_H_v),
	  .Ready_H     (Ready_H_v),
	  .Data_H      (MemData_H_v),
	  .Address_A   (GenomeAddress_L),
	  .Read_A      (GenomeRead_L),
	  .Burst_A     (Burst_L),
	  .BurstEnd_A  (BurstEnd_L),
	  .FirstWord_A (FirstWord_L),
	  .Ready_A     (GenomeReady_L),
	  .Data_A      (GenomeData_L),
	  .Address_B   (GenomeAddress_H),
	  .Read_B      (GenomeRead_H),
	  .Burst_B     (Burst_H),
	  .BurstEnd_B  (BurstEnd_H),
	  .FirstWord_B (FirstWord_H),
	  .Ready_B     (GenomeReady_H),
	  .Data_B      (GenomeData_H),
	  .Merged      ()
    );
```

</details>

<div dir="rtl">

## ۵. خلاصه

- `MC_Port` یک کانال را نوبتی (round robin) و **برای هر strobe** تقسیم می‌کند.
- چون `Ready` برچسب ندارد، `Head` یادش می‌ماند جواب مال کیست. فقط یک درخواست در راه است.
- strobe بی‌نوبت گم نمی‌شود: نگه داشته و دوباره فرستاده می‌شود.
- `MC_PortPool` نیمی از هسته‌ها را روی کانال `_L` و نیمی را روی کانال `_H` می‌گذارد.
- اگر دو lane یک هسته هم‌زمان یک آدرس بخواهند، فقط یک بار پرسیده می‌شود.
- با `POOL = 2` هر کانال می‌تواند به هر هسته کمک کند، ولی هر درخواست فقط یک بار به DRAM می‌رسد.

</div>
