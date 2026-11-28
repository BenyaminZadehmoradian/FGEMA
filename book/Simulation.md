<div dir="rtl">

# آزمایش FGEMA در شبیه‌سازی: `tb_fgema.v` و اسکریپت‌های `sim/`

**در یک جمله:** `tb_fgema.v` همان testbench تک‌هسته‌ای GEMA است که به‌جای یک `LISA`، کل `MC_Top` را
آزمایش می‌کند. مدل DRAM آن دست نخورده از GEMA آمده است، و جواب هر read در آخر با جواب خود GEMA مقایسه
می‌شود.

- فایل اصلی GEMA: `hardware/ise-projects/gema-singlecore/LISA_TB.v` (یک نسخه در `GEMA_Core/LISA_TB.v`)
- فایل FGEMA: [`sim/tb_fgema.v`](../sim/tb_fgema.v)، و اسکریپت‌ها: [`sim/run_sim.sh`](../sim/run_sim.sh)،
  [`sim/fgema.prj`](../sim/fgema.prj)، [`sim/isim_run.tcl`](../sim/isim_run.tcl)،
  [`sim/check_results.py`](../sim/check_results.py)، [`sim/gcc14.sh`](../sim/gcc14.sh)،
  پوشه‌های [`sim/ip/`](../sim/ip/) و [`sim/unit/`](../sim/unit/)
- `tb_fgema.v` **۲۶ تغییر** دارد که از 1 تا 26 شماره خورده‌اند. بقیه‌ی فایل‌ها کد تازه هستند.
- ساخت همین طرح روی FPGA در فصل [Build](Build.md) آمده است.

## ۱. testbench چیست؟

یک طرح سخت‌افزاری به‌تنهایی کاری نمی‌کند. کسی باید به آن کلاک بدهد، داده بدهد، و جوابش را بخواند.
testbench همین «میز آزمایش» است. مثل شبیه‌ساز رانندگی: ماشین واقعی است، ولی جاده و ترافیک ساختگی‌اند.

`tb_fgema.v` چهار کار می‌کند:

1. **readها را می‌دهد:** 500 read، هر کدام 1024 nt.
2. **نقش DRAM را بازی می‌کند:** وقتی `MC_Top` آدرسی می‌خواهد، داده را از آرایه‌های بزرگ می‌خواند و با کمی
   تأخیر برمی‌گرداند.
3. **جواب‌ها را می‌نویسد:** هر جواب در یک فایل، همراه با شماره‌ی read.
4. **پایان را تشخیص می‌دهد:** وقتی 500 جواب آمد، می‌ایستد.

![bench](fig/Simulation/fig_bench.svg)

## ۲. ورودی‌ها

### فایل‌های داده

داده‌ها در پوشه‌ی `data/` فشرده (`.xz`) هستند. `run_sim.sh` اگر آن‌ها را باز نشده ببیند، `data/unpack.sh`
را اجرا می‌کند. آن اسکریپت sha256 هر فایل را هم بررسی می‌کند.

testbench این فایل‌ها را با `$readmemb` می‌خواند:

| فایل | آرایه | چیست |
|---|---|---|
| `SRAM_10M.txt` | `Memory` | ژنوم مرجع |
| `TransformedIndex_SRAM_10M.txt` | `TransformedIndexMem` | جدول TI |
| `PredictionDS0..20_SRAM_10M.txt` | `PredictionDS_0` تا `PredictionDS_20` | ۲۱ جدول بزرگ که در DRAM هستند |
| `InexactReads_1024_500_SRAM_2.txt` | `Reads` | 500 read با 2% خطا |

### یک read چطور تکه‌تکه می‌شود؟

GEMA هر read را در تکه‌های 21 حرفی (`KMer_Size = 21`) پردازش می‌کند. هر حرف (nt) 2 بیت است، پس هر تکه
(chunk) 42 بیت است (`DW = 42`).

مثال با اعداد همین آزمایش:

1. طول read: 1024 nt، یعنی `RRNB = 2048` بیت.
2. تعداد chunk: `49`، چون `48 × 21 = 1008` کم است و `49 × 21 = 1029` کافی است.
3. `1029 - 1024 = 5` حرف اضافه است. این 5 حرف «نامعتبر» هستند (`NInvalid = 5`).
4. chunk 0 فقط 16 حرف واقعی دارد. بقیه‌اش (10 بیت) صفر است.

![chunks](fig/Simulation/fig_chunks.svg)

## ۳. مدل DRAM (همان مدل GEMA)

### از کجا آمده؟

بخش مدل memory در `tb_fgema.v` (خط 766 تا 1060) هیچ علامت تغییری ندارد. این بخش را با خط 1472 تا 1766 از
`GEMA_Core/LISA_TB.v` (بعد از حذف CR) مقایسه کردیم و **دقیقاً یکسان** بود. یعنی FGEMA با همان DRAM ساختگیِ
GEMA آزمایش می‌شود، با همان تأخیرها: `tRCD = 11` و `tCAS = 11` (نانوثانیه).

### آدرس به کدام جدول می‌رود؟

آدرس DRAM هر مسیر 25 بیت است (`Address_L[MIW:0]` با `MIW = 24`). بیت بالایی تعیین می‌کند کدام memory:

- اگر بیت 24 برابر `1` باشد: یکی از ۲۱ جدول `PredictionDS`. بیت‌های 23 تا 19 شماره‌ی جدول هستند (5 بیت،
  `NBDW = 5`)، و بیت‌های 18 تا 0 شماره‌ی خانه.
- اگر بیت 24 برابر `0` باشد: ژنوم (`Memory`)، با بیت‌های 23 تا 0.

مثال: آدرس `1_00011_0000000000000000101` یعنی جدول `PredictionDS_3`، خانه‌ی 5.

![address](fig/Simulation/fig_address.svg)

### تأخیر جواب

مدل در هر لبه‌ی بالارونده‌ی کلاک (هر 10 ns) نگاه می‌کند که `Read_L` فعال است یا نه.

- اگر read **بیرون از burst** باشد (`Burst_L = 0`)، مدل با `#tCAS` به اندازه‌ی 11 ns صبر می‌کند، بعد داده و
  `Ready_L` را می‌دهد. یعنی کمی بیشتر از یک کلاک.
- اگر **داخل burst** باشد، کلمه‌ها بدون صبر پشت سر هم می‌آیند. شمارنده‌ی `BurstCounter_L` کلمه‌ها را
  می‌شمارد. وقتی از 8 گذشت، یک بار دیگر 11 ns صبر می‌شود و شمارنده دوباره 1 می‌شود.
- با `BurstEnd_L` شمارنده صفر می‌شود.
- `tRCD` تعریف شده است، ولی خط‌هایی که از آن استفاده می‌کنند (برای `FirstWord_L`) در خود GEMA هم comment
  شده‌اند.

مسیر H دقیقاً همین را با `Read_H` و `Burst_H` انجام می‌دهد.

</div>

<details>
<summary dir="rtl">کد دقیق مدل DRAM مسیر L (خط 766 تا 903 در tb_fgema.v)</summary>

```verilog
always @ (posedge Clk) begin
	Ready_L <=1'b0;
	if(Read_L) begin
		BurstCounter_L = BurstCounter_L + 1;
		//if(FirstWord_L) begin
		//	#tRCD;
		//	#tCAS;
		//end
		if(~Burst_L) begin
			if(BurstEnd_L) begin
				BurstCounter_L = 0;
			end
			#tCAS;
		end
		else if((BurstCounter_L>8)&&(~BurstEnd_L)) begin
			#tCAS;
			BurstCounter_L = 1;
		end
		else if(BurstEnd_L) begin
			BurstCounter_L = 0;
		end
		if(Address_L[MIW]) begin
			case(Address_L[MIW-1:MIW-NBDW])
				5'b00000: begin
					MemData_L <= PredictionDS_0[Address_L[MIW-NBDW-1:0]];
					//if(~MemDataReceived)
						Ready_L <= 1'b1;
				end
				5'b00001: begin
					MemData_L <= PredictionDS_1[Address_L[MIW-NBDW-1:0]];
					//if(~MemDataReceived)
						Ready_L <= 1'b1;
				end
				5'b00010: begin
					MemData_L <= PredictionDS_2[Address_L[MIW-NBDW-1:0]];
					//if(~MemDataReceived)
						Ready_L <= 1'b1;
				end
				5'b00011: begin
					MemData_L <= PredictionDS_3[Address_L[MIW-NBDW-1:0]];
					//if(~MemDataReceived)
						Ready_L <= 1'b1;
				end
				5'b00100: begin
					MemData_L <= PredictionDS_4[Address_L[MIW-NBDW-1:0]];
					//if(~MemDataReceived)
						Ready_L <= 1'b1;
				end
				5'b00101: begin
					MemData_L <= PredictionDS_5[Address_L[MIW-NBDW-1:0]];
					//if(~MemDataReceived)
						Ready_L <= 1'b1;
				end
				5'b00110: begin
					MemData_L <= PredictionDS_6[Address_L[MIW-NBDW-1:0]];
					//if(~MemDataReceived)
						Ready_L <= 1'b1;
				end
				5'b00111: begin
					MemData_L <= PredictionDS_7[Address_L[MIW-NBDW-1:0]];
					//if(~MemDataReceived)
						Ready_L <= 1'b1;
				end
				5'b01000: begin
					MemData_L <= PredictionDS_8[Address_L[MIW-NBDW-1:0]];
					//if(~MemDataReceived)
						Ready_L <= 1'b1;
				end
				5'b01001: begin
					MemData_L <= PredictionDS_9[Address_L[MIW-NBDW-1:0]];
					//if(~MemDataReceived)
						Ready_L <= 1'b1;
				end
				5'b01010: begin
					MemData_L <= PredictionDS_10[Address_L[MIW-NBDW-1:0]];
					//if(~MemDataReceived)
						Ready_L <= 1'b1;
				end
				5'b01011: begin
					MemData_L <= PredictionDS_11[Address_L[MIW-NBDW-1:0]];
					//if(~MemDataReceived)
						Ready_L <= 1'b1;
				end
				5'b01100: begin
					MemData_L <= PredictionDS_12[Address_L[MIW-NBDW-1:0]];
					//if(~MemDataReceived)
						Ready_L <= 1'b1;
				end
				5'b01101: begin
					MemData_L <= PredictionDS_13[Address_L[MIW-NBDW-1:0]];
					//if(~MemDataReceived)
						Ready_L <= 1'b1;
				end
				5'b01110: begin
					MemData_L <= PredictionDS_14[Address_L[MIW-NBDW-1:0]];
					//if(~MemDataReceived)
						Ready_L <= 1'b1;
				end
				5'b01111: begin
					MemData_L <= PredictionDS_15[Address_L[MIW-NBDW-1:0]];
					//if(~MemDataReceived)
						Ready_L <= 1'b1;
				end
				5'b10000: begin
					MemData_L <= PredictionDS_16[Address_L[MIW-NBDW-1:0]];
					//if(~MemDataReceived)
						Ready_L <= 1'b1;
				end
				5'b10001: begin
					MemData_L <= PredictionDS_17[Address_L[MIW-NBDW-1:0]];
					//if(~MemDataReceived)
						Ready_L <= 1'b1;
				end
				5'b10010: begin
					MemData_L <= PredictionDS_18[Address_L[MIW-NBDW-1:0]];
					//if(~MemDataReceived)
						Ready_L <= 1'b1;
				end
				5'b10011: begin
					MemData_L <= PredictionDS_19[Address_L[MIW-NBDW-1:0]];
					//if(~MemDataReceived)
						Ready_L <= 1'b1;
				end
				5'b10100: begin
					MemData_L <= PredictionDS_20[Address_L[MIW-NBDW-1:0]];
					//if(~MemDataReceived)
						Ready_L <= 1'b1;
				end
				default: begin
				end
			endcase
		end
		else begin
			MemData_L <= Memory[Address_L[MIW-1:0]];
			Ready_L   <= 1'b1;
		end
	end
end
```

</details>

<div dir="rtl">

</div>

<details>
<summary dir="rtl">کد دقیق مدل DRAM مسیر H (خط 905 تا 1042 در tb_fgema.v)</summary>

```verilog
always @ (posedge Clk) begin
	Ready_H <=1'b0;
	if(Read_H) begin
		BurstCounter_H = BurstCounter_H + 1;
		//if(FirstWord_H) begin
		//	#tRCD;
		//	#tCAS;
		//end
		if(~Burst_H) begin
			if(BurstEnd_H) begin
				BurstCounter_H = 0;
			end
			#tCAS;
		end
		else if((BurstCounter_H>8)&&(~BurstEnd_H)) begin
			#tCAS;
			BurstCounter_H = 1;
		end
		else if(BurstEnd_H) begin
			BurstCounter_H = 0;
		end
		if(Address_H[MIW]) begin
			case(Address_H[MIW-1:MIW-NBDW])
				5'b00000: begin
					MemData_H <= PredictionDS_0[Address_H[MIW-NBDW-1:0]];
					//if(~MemDataReceived)
						Ready_H <= 1'b1;
				end
				5'b00001: begin
					MemData_H <= PredictionDS_1[Address_H[MIW-NBDW-1:0]];
					//if(~MemDataReceived)
						Ready_H <= 1'b1;
				end
				5'b00010: begin
					MemData_H <= PredictionDS_2[Address_H[MIW-NBDW-1:0]];
					//if(~MemDataReceived)
						Ready_H <= 1'b1;
				end
				5'b00011: begin
					MemData_H <= PredictionDS_3[Address_H[MIW-NBDW-1:0]];
					//if(~MemDataReceived)
						Ready_H <= 1'b1;
				end
				5'b00100: begin
					MemData_H <= PredictionDS_4[Address_H[MIW-NBDW-1:0]];
					//if(~MemDataReceived)
						Ready_H <= 1'b1;
				end
				5'b00101: begin
					MemData_H <= PredictionDS_5[Address_H[MIW-NBDW-1:0]];
					//if(~MemDataReceived)
						Ready_H <= 1'b1;
				end
				5'b00110: begin
					MemData_H <= PredictionDS_6[Address_H[MIW-NBDW-1:0]];
					//if(~MemDataReceived)
						Ready_H <= 1'b1;
				end
				5'b00111: begin
					MemData_H <= PredictionDS_7[Address_H[MIW-NBDW-1:0]];
					//if(~MemDataReceived)
						Ready_H <= 1'b1;
				end
				5'b01000: begin
					MemData_H <= PredictionDS_8[Address_H[MIW-NBDW-1:0]];
					//if(~MemDataReceived)
						Ready_H <= 1'b1;
				end
				5'b01001: begin
					MemData_H <= PredictionDS_9[Address_H[MIW-NBDW-1:0]];
					//if(~MemDataReceived)
						Ready_H <= 1'b1;
				end
				5'b01010: begin
					MemData_H <= PredictionDS_10[Address_H[MIW-NBDW-1:0]];
					//if(~MemDataReceived)
						Ready_H <= 1'b1;
				end
				5'b01011: begin
					MemData_H <= PredictionDS_11[Address_H[MIW-NBDW-1:0]];
					//if(~MemDataReceived)
						Ready_H <= 1'b1;
				end
				5'b01100: begin
					MemData_H <= PredictionDS_12[Address_H[MIW-NBDW-1:0]];
					//if(~MemDataReceived)
						Ready_H <= 1'b1;
				end
				5'b01101: begin
					MemData_H <= PredictionDS_13[Address_H[MIW-NBDW-1:0]];
					//if(~MemDataReceived)
						Ready_H <= 1'b1;
				end
				5'b01110: begin
					MemData_H <= PredictionDS_14[Address_H[MIW-NBDW-1:0]];
					//if(~MemDataReceived)
						Ready_H <= 1'b1;
				end
				5'b01111: begin
					MemData_H <= PredictionDS_15[Address_H[MIW-NBDW-1:0]];
					//if(~MemDataReceived)
						Ready_H <= 1'b1;
				end
				5'b10000: begin
					MemData_H <= PredictionDS_16[Address_H[MIW-NBDW-1:0]];
					//if(~MemDataReceived)
						Ready_H <= 1'b1;
				end
				5'b10001: begin
					MemData_H <= PredictionDS_17[Address_H[MIW-NBDW-1:0]];
					//if(~MemDataReceived)
						Ready_H <= 1'b1;
				end
				5'b10010: begin
					MemData_H <= PredictionDS_18[Address_H[MIW-NBDW-1:0]];
					//if(~MemDataReceived)
						Ready_H <= 1'b1;
				end
				5'b10011: begin
					MemData_H <= PredictionDS_19[Address_H[MIW-NBDW-1:0]];
					//if(~MemDataReceived)
						Ready_H <= 1'b1;
				end
				5'b10100: begin
					MemData_H <= PredictionDS_20[Address_H[MIW-NBDW-1:0]];
					//if(~MemDataReceived)
						Ready_H <= 1'b1;
				end
				default: begin
				end
			endcase
		end
		else begin
			MemData_H <= Memory[Address_H[MIW-1:0]];
			Ready_H   <= 1'b1;
		end
	end
end
```

</details>

<div dir="rtl">

### جدول TI

جدول TI ساده‌تر است: هر خواندن (`ReadTI_L` یا `ReadTI_H`) همیشه 11 ns صبر می‌کند و بعد جواب را با
`TIReady` می‌دهد. burst ندارد.

</div>

<details>
<summary dir="rtl">کد دقیق مدل جدول TI (خط 1044 تا 1060 در tb_fgema.v)</summary>

```verilog
always @ (posedge Clk) begin
	TIReady_L <= 1'b0;
	if(ReadTI_L) begin
		#tCAS;
		TransformedIndex_L <= TransformedIndexMem[TIAddress_L];
		TIReady_L          <= 1'b1;
	end
end

always @ (posedge Clk) begin
	TIReady_H <= 1'b0;
	if(ReadTI_H) begin
		#tCAS;
		TransformedIndex_H <= TransformedIndexMem[TIAddress_H];
		TIReady_H          <= 1'b1;
	end
end
```

</details>

<div dir="rtl">

### کلاک و reset

- `HalfPeriod = 5`، پس هر کلاک 10 ns است.
- `Reset` در زمان 5 ns بالا می‌رود و 30 ns بعد پایین می‌آید.
- شمارنده‌ی `ccc` از زمان صفر، در هر کلاک یکی زیاد می‌شود. عدد آخر آزمایش همین است.

</div>

<details>
<summary dir="rtl">کد دقیق reset (خط 347 تا 353 در tb_fgema.v)</summary>

```verilog
initial 
begin
    #HalfPeriod; 
    Reset = 1'b1;
    #(HalfPeriod*6);
    Reset = 1'b0;
end
```

</details>

<div dir="rtl">

</div>

<details>
<summary dir="rtl">کد دقیق شمارنده‌ی کلاک (خط 384 تا 387 در tb_fgema.v)</summary>

```verilog
reg  [31:0] ccc = 0;
always @ (posedge Clk) begin
	ccc = ccc+1;
end
```

</details>

<div dir="rtl">

</div>

<details>
<summary dir="rtl">کد دقیق کلاک (خط 636 تا 643 در tb_fgema.v)</summary>

```verilog
always 
begin
    Clk = 1'b1; 
    #HalfPeriod;

    Clk = 1'b0;
    #HalfPeriod;
end
```

</details>

<div dir="rtl">

## ۴. پایان آزمایش و نتیجه

1. هر کلاکی که `Finish` (همان `ResultValid` از `MC_Top`) بالا باشد، یک جواب در دو فایل نوشته می‌شود.
   `ReadId_Results_1024_500_LISA_2.txt` شماره‌ی read را هم دارد (`result_id`).
2. شمارنده‌ی `produced` یکی زیاد می‌شود.
3. وقتی `produced` به 500 برسد، testbench این را چاپ می‌کند و می‌ایستد:

</div>

```text
ALL PASS  (500 results, <clocks> clocks)
```

<div dir="rtl">

توجه: «ALL PASS» فقط یعنی **همه‌ی 500 جواب آمدند**. درست بودن جواب‌ها را `check_results.py` جدا بررسی
می‌کند (بخش ۶).

اگر 20000 کلاک بگذرد و هیچ جواب تازه‌ای نیاید، یک **watchdog** پیام `FATAL: no-progress stall` چاپ می‌کند و
شبیه‌سازی را می‌ایستاند. پس اگر طرح گیر کند، آزمایش بی‌صدا تا ابد نمی‌چرخد.

**نتیجه‌ی اندازه‌گیری‌شده:** با `NC = 4`، `L = 1024` و 500 read، FGEMA به **49,556 کلاک** نیاز دارد، و جواب
هر 500 read با جواب GEMA یکی است (500/500).

## ۵. تغییرها یکی‌یکی

علامت‌ها همان شکلِ فصل [LISA.v](LISA.md) را دارند: خط‌های `- GEMA had:` کد قدیمی GEMA هستند، بقیه‌ی خط‌های
بین دو علامت کد تازه‌ی FGEMA.

یک نکته درباره‌ی فایل مرجع: توضیح بالای `tb_fgema.v` می‌گوید هر خط بیرون از علامت‌ها، عین `LISA_TB.v` در
`gema-singlecore` است. نسخه‌ی `GEMA_Core/LISA_TB.v` در این repo بلندتر است (2139 خط، با گزینه‌های comment‌شده‌ی
زیاد و مثلاً `NReads = 500` به‌جای 1000). پس اگر علامت‌ها را برگردانیم، نتیجه با **این نسخه** خط به خط یکی
نمی‌شود. ولی همان‌طور که در بخش ۳ گفتیم، کل مدل DRAM با این نسخه یکی است.

برای دیدن کد دقیق، روی «کد دقیق» بزنید.

### تغییر 1: سرِ فایل

8 خط توضیح. هیچ کدی ندارد. پیش‌فرض‌ها را هم می‌گوید: `NC=4`، `POOL=1`، `FEEDW=1`.

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 1 (خط 1 تا 10 در tb_fgema.v)</summary>

```verilog
//===== MCGEMA CHANGE #1 START : ADDED vs GEMA (8 line(s)) — file header =====
// tb_fgema.v -- GEMA's own single-core testbench (LISA_TB.v, gema-singlecore) adapted
// to the FGEMA multicore top (MC_Top of mcgema-clean over unmodified GEMA cores).
// The same 26 numbered changes are used for GEMA-X's tb_gemax.v (*cross-study*).
// MC_Top options other than NC, FEEDW and POOL are set by the defaults in MC_Top.v.
// Every line outside the numbered change markers is GEMA's LISA_TB.v byte for byte
// (line endings normalized CRLF -> LF). Every edit is inside a marker, numbered in
// file order; '- GEMA had:' lines quote the GEMA lines an edit replaced or removed.
// Target: L=1024 nt, 500 reads, 2% error. Default: NC=4, POOL=1, FEEDW=1.
//===== MCGEMA CHANGE #1 END =====
```

</details>

<div dir="rtl">

### تغییر 2: اسم تازه و سه parameter

اسم ماژول از `LISA_TB` به `tb_fgema` عوض شده است. سه parameter اضافه شده‌اند: `NC = 4`، `POOL = 1` و
`FEEDW = 1`. می‌شود آن‌ها را هنگام اجرا با `fuse -generic_top K=V` عوض کرد. بقیه‌ی گزینه‌های `MC_Top` همان
پیش‌فرض‌های `MC_Top.v` هستند.

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 2 (خط 14 تا 23 در tb_fgema.v)</summary>

```verilog
//===== MCGEMA CHANGE #2 START : MODIFIED vs GEMA (7 new line(s), replaces 1) — new top name; NC, POOL and FEEDW as top-level parameters =====
//       - GEMA had: module LISA_TB;
module tb_fgema;

// FGEMA configuration. Override with fuse -generic_top K=V; the other MC_Top
// options (POOLANSCHK, POOLREG, POOLLOOKAHEAD, PIPE*) are MC_Top defaults.
parameter NC            = 4;      // number of GEMA cores (4 = the 100 MHz point)
parameter POOL          = 1;
parameter FEEDW         = 1;      // chunks per feed transfer
//===== MCGEMA CHANGE #2 END =====
```

</details>

<div dir="rtl">

### تغییرهای 3 و 4: 500 read با طول 1024

- تغییر 3: `NReads` و `NR` از 1000 به 500.
- تغییر 4: `RRNB = 2048`، `NInvalid = 5` و `NoC = 49`. حساب این سه عدد در بخش ۲ آمد.

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 3 (خط 38 تا 43 در tb_fgema.v)</summary>

```verilog
//===== MCGEMA CHANGE #3 START : MODIFIED vs GEMA (2 new line(s), replaces 2) — 500 reads =====
//       - GEMA had: localparam NReads     = 1000;
//       - GEMA had: integer    NR         = 1000;
localparam NReads     = 500;
integer    NR         = 500;
//===== MCGEMA CHANGE #3 END =====
```

</details>

<details>
<summary dir="rtl">کد دقیق تغییر 4 (خط 46 تا 53 در tb_fgema.v)</summary>

```verilog
//===== MCGEMA CHANGE #4 START : MODIFIED vs GEMA (3 new line(s), replaces 3) — read length 1024 nt =====
//       - GEMA had: localparam RRNB       = 42;        // 21
//       - GEMA had: localparam NInvalid   = 0;
//       - GEMA had: localparam NoC        = 1;
localparam RRNB       = 2048;      // 1024 nt x 2 bits
localparam NInvalid   = 5;         // 49*21 - 1024 = 5 invalid nt in the first chunk
localparam NoC        = 49;        // ceil(1024/21) chunks per read
//===== MCGEMA CHANGE #4 END =====
```

</details>

<div dir="rtl">

### تغییرهای 5 و 6: سیم‌های حذف‌شده

- تغییر 5: سیم‌های `Start_L0..L3` و `End_L0..L3` حذف شدند. این‌ها داخل هر هسته در `MC_Top` می‌مانند و فقط
  ابزار زمان‌سنجی GEMA از آن‌ها استفاده می‌کرد.
- تغییر 6: register `Start` حذف شد. `MC_Top` ورودی `Start` ندارد؛ خودش هسته‌ها را راه می‌اندازد.

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 5 (خط 55 تا 64 در tb_fgema.v)</summary>

```verilog
//===== MCGEMA CHANGE #5 : REMOVED vs GEMA (8 line(s)) — per-layer Start/End strobes are internal to each core in MC_Top; only GEMA's layer-timing profiler used them =====
//       - GEMA had: wire Start_L0;
//       - GEMA had: wire Start_L1;
//       - GEMA had: wire Start_L2;
//       - GEMA had: wire Start_L3;
//       - GEMA had: wire End_L0;
//       - GEMA had: wire End_L1;
//       - GEMA had: wire End_L2;
//       - GEMA had: wire End_L3;
//===== MCGEMA CHANGE #5 END =====
```

</details>

<details>
<summary dir="rtl">کد دقیق تغییر 6 (خط 68 تا 70 در tb_fgema.v)</summary>

```verilog
//===== MCGEMA CHANGE #6 : REMOVED vs GEMA (1 line(s)) — MC_Top has no Start input; the management layer starts the cores =====
//       - GEMA had: reg             Start;
//===== MCGEMA CHANGE #6 END =====
```

</details>

<div dir="rtl">

### تغییر 7: `InputDataReady` حالا `wire` است

در GEMA یک `reg` بود. حالا feed از نوع valid/ready است و این سیگنال با یک `assign` ساخته می‌شود (تغییر 22).

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 7 (خط 73 تا 76 در tb_fgema.v)</summary>

```verilog
//===== MCGEMA CHANGE #7 START : MODIFIED vs GEMA (1 new line(s), replaces 1) — feed valid is combinational in the valid/ready feed =====
//       - GEMA had: reg             InputDataReady;
wire            InputDataReady;   // feed valid (MC_Top FillValid), driven by the feed below
//===== MCGEMA CHANGE #7 END =====
```

</details>

<div dir="rtl">

### تغییر 8: دو register ثبت دسترسی حذف شدند

`MemoryAccess_L` و `MemoryAccess_H` فقط برای log دسترسی‌های GEMA بودند.

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 8 (خط 79 تا 82 در tb_fgema.v)</summary>

```verilog
//===== MCGEMA CHANGE #8 : REMOVED vs GEMA (2 line(s)) — only used by GEMA's per-read memory-access log (removed) =====
//       - GEMA had: reg             MemoryAccess_L;
//       - GEMA had: reg             MemoryAccess_H;
//===== MCGEMA CHANGE #8 END =====
```

</details>

<div dir="rtl">

### تغییر 9: `InputData` با عرض `FEEDW × 42`

حالا `wire` است و در هر انتقال `FEEDW` chunk را حمل می‌کند. با `FEEDW = 1` همان 42 بیت GEMA است.

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 9 (خط 107 تا 110 در tb_fgema.v)</summary>

```verilog
//===== MCGEMA CHANGE #9 START : MODIFIED vs GEMA (1 new line(s), replaces 1) — FEEDW chunks per transfer, driven by the feed below =====
//       - GEMA had: reg  [DW-1:0]   InputData;
wire [FEEDW*DW-1:0] InputData;    // feed data (MC_Top FillData): FEEDW chunks per transfer
//===== MCGEMA CHANGE #9 END =====
```

</details>

<div dir="rtl">

### تغییر 10: registerهای feed قدیمی حذف شدند

`Read_Reg` و `TempReg` حذف شدند. feed تازه chunkها را مستقیم از آرایه‌ی `Reads` می‌بُرد.

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 10 (خط 119 تا 122 در tb_fgema.v)</summary>

```verilog
//===== MCGEMA CHANGE #10 : REMOVED vs GEMA (2 line(s)) — GEMA's one-read feed registers; the FGEMA feed cuts chunks from Reads directly =====
//       - GEMA had: reg  [RRNB-1:0] Read_Reg;
//       - GEMA had: reg  [(KMer_Size-NInvalid)*2-1:0] TempReg;
//===== MCGEMA CHANGE #10 END =====
```

</details>

<div dir="rtl">

### تغییرهای 11، 12 و 13: شمارنده‌های زمان‌سنجی GEMA حذف شدند

- تغییر 11: `Done` و `Corrected` (وضعیت تک‌هسته).
- تغییر 12: 13 شمارنده‌ی چرخه‌ی memory برای هر read.
- تغییر 13: `counter` و `StartFlag` بلوک پایانی GEMA.

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 11 (خط 144 تا 147 در tb_fgema.v)</summary>

```verilog
//===== MCGEMA CHANGE #11 : REMOVED vs GEMA (2 line(s)) — per-core status of the single core; not used by the FGEMA test =====
//       - GEMA had: wire            Done;
//       - GEMA had: wire            Corrected;
//===== MCGEMA CHANGE #11 END =====
```

</details>

<details>
<summary dir="rtl">کد دقیق تغییر 12 (خط 153 تا 167 در tb_fgema.v)</summary>

```verilog
//===== MCGEMA CHANGE #12 : REMOVED vs GEMA (13 line(s)) — chunk count and memory-cycle counters per read of the single core (GEMA profiling, removed) =====
//       - GEMA had: integer r                = 0;
//       - GEMA had: integer TICyclesCnt_L    = 0;
//       - GEMA had: integer CPOCyclesCnt_L   = 0;
//       - GEMA had: integer IPBWTCyclesCnt_L = 0;
//       - GEMA had: integer MemCyclesCnt_L   = 0;
//       - GEMA had: integer TIFlag_L         = 0;
//       - GEMA had: integer MemFlag_L        = 0;
//       - GEMA had: integer TICyclesCnt_H    = 0;
//       - GEMA had: integer CPOCyclesCnt_H   = 0;
//       - GEMA had: integer IPBWTCyclesCnt_H = 0;
//       - GEMA had: integer MemCyclesCnt_H   = 0;
//       - GEMA had: integer TIFlag_H         = 0;
//       - GEMA had: integer MemFlag_H        = 0;
//===== MCGEMA CHANGE #12 END =====
```

</details>

<details>
<summary dir="rtl">کد دقیق تغییر 13 (خط 170 تا 173 در tb_fgema.v)</summary>

```verilog
//===== MCGEMA CHANGE #13 : REMOVED vs GEMA (2 line(s)) — per-read cycle counter and start flag of GEMA's end block (replaced) =====
//       - GEMA had: integer counter          = 0;
//       - GEMA had: integer StartFlag        = 0;
//===== MCGEMA CHANGE #13 END =====
```

</details>

<div dir="rtl">

### تغییر 14: `MC_Top` به‌جای `LISA`

این مهم‌ترین تغییر است. `LISA UUT` حذف شد و `MC_Top UUT` جایش آمد. portهای memory به همان سیم‌های مدل DRAM
در GEMA وصل شده‌اند. پس مدل DRAM لازم نبود عوض شود.

چند سیم تازه که GEMA نداشت:

- `cfg_valid`، `cfg_done` و `cfg_ready`: دست‌دادن پیکربندی، یک بار قبل از اولین chunk.
- `result_id`: هر جواب مال کدام read است. لازم است، چون با چند هسته جواب‌ها به ترتیب نمی‌آیند.
- `produced`: تعداد جواب‌هایی که آمده‌اند.

اتصال‌های ثابت:

- `ErrorAck = 0`، `BufferEnded = 0` (برای همه‌ی هسته‌ها)، و `ResultReady = 1`. یعنی testbench هر جوابی را
  همان لحظه می‌پذیرد.

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 14 (خط 175 تا 282 در tb_fgema.v)</summary>

```verilog
//===== MCGEMA CHANGE #14 START : MODIFIED vs GEMA (50 new line(s), replaces 56) — MC_Top instead of LISA; its memory ports go to GEMA's memory models, its result stream to GEMA's result nets =====
//       - GEMA had: LISA UUT
//       - GEMA had: 	 (.Clk                (Clk),
//       - GEMA had: 	  .Reset              (Reset),
//       - GEMA had: 	  .Start              (Start),
//       - GEMA had: 	  .InputDataReady     (InputDataReady),
//       - GEMA had: 	  .Ready_L            (Ready_L),
//       - GEMA had: 	  .Ready_H            (Ready_H),
//       - GEMA had: 	  .TIReady_L          (TIReady_L),
//       - GEMA had: 	  .TIReady_H          (TIReady_H),
//       - GEMA had: 	  .InputData          (InputData),
//       - GEMA had: 	  .N                  (N),
//       - GEMA had: 	  .NumOfReads         (NumOfReads),
//       - GEMA had: 	  .NumOfChunks        (NumOfChunks),
//       - GEMA had: 	  .NInvalidBits       (NInvalidBits),
//       - GEMA had: 	  .MemData_L          (MemData_L),
//       - GEMA had: 	  .MemData_H          (MemData_H),
//       - GEMA had: 	  .TransformedIndex_L (TransformedIndex_L),
//       - GEMA had: 	  .TransformedIndex_H (TransformedIndex_H),
//       - GEMA had:       .Address_L          (Address_L),
//       - GEMA had: 	  .Address_H          (Address_H),
//       - GEMA had: 	  .TIAddressReg_L     (TIAddress_L),
//       - GEMA had: 	  .TIAddressReg_H     (TIAddress_H),
//       - GEMA had: 	  .ChunkCounter       (ChunkCounter),
//       - GEMA had: 	  .OutLow             (Low),
//       - GEMA had: 	  .OutHigh            (High),
//       - GEMA had: 	  .InputDataReceived  (InputDataReceived),
//       - GEMA had: 	  .Read_L             (Read_L),
//       - GEMA had: 	  .Read_H             (Read_H),
//       - GEMA had: 	  .Burst_L            (Burst_L),
//       - GEMA had: 	  .Burst_H            (Burst_H),
//       - GEMA had: 	  //.FirstWord_L        (FirstWord_L),
//       - GEMA had: 	  //.FirstWord_H        (FirstWord_H),
//       - GEMA had: 	  .BurstEnd_L         (BurstEnd_L),
//       - GEMA had: 	  .BurstEnd_H         (BurstEnd_H),
//       - GEMA had: 	  .ReadTI_L           (ReadTI_L),
//       - GEMA had: 	  .ReadTI_H           (ReadTI_H),
//       - GEMA had: 	  .CorrectedChunk     (Corrected),
//       - GEMA had: 	  .Finish             (Finish),
//       - GEMA had: 	  .True               (True),
//       - GEMA had: 	  .False              (False),
//       - GEMA had: 	  .Done               (Done),
//       - GEMA had: 	.Start_L0 (Start_L0),
//       - GEMA had: 	.Start_L1 (Start_L1),
//       - GEMA had: 	.Start_L2 (Start_L2),
//       - GEMA had: 	.Start_L3 (Start_L3),
//       - GEMA had: 	.End_L0 (End_L0),
//       - GEMA had: 	.End_L1 (End_L1),
//       - GEMA had: 	.End_L2 (End_L2),
//       - GEMA had: 	.End_L3 (End_L3),
//       - GEMA had: 	.Search_L_L0 (Search_L_L0),
//       - GEMA had: 	.Search_H_L0 (Search_H_L0),
//       - GEMA had: 	.Search_L_L1 (Search_L_L1),
//       - GEMA had: 	.Search_H_L1 (Search_H_L1),
//       - GEMA had: 	.Search_L_L2 (Search_L_L2),
//       - GEMA had: 	.Search_H_L2 (Search_H_L2)
//       - GEMA had:     );
// FGEMA nets with no GEMA counterpart
reg             cfg_valid = 0;    // configuration handshake (NumOfChunks) before the first chunk
reg             cfg_done  = 0;
wire            cfg_ready;
wire [15:0]     result_id;        // which read a result answers
integer         produced  = 0;    // results received

MC_Top #(.NC(NC), .FEEDW(FEEDW), .POOL(POOL)) UUT
	 (.Clk                (Clk),
	  .Reset              (Reset),
	  .N                  (N),
	  .NumOfReads         (NumOfReads),
	  .NumOfChunks        (NumOfChunks),
	  .NInvalidBits       (NInvalidBits),
	  .CfgValid           (cfg_valid),
	  .CfgReady           (cfg_ready),
	  .ErrorAck           (1'b0),
	  .FillValid          (InputDataReady),
	  .FillData           (InputData),
	  .FillReady          (InputDataReceived),
	  .BufferEnded        ({NC{1'b0}}),
	  .ResultValid        (Finish),
	  .ResultReady        (1'b1),
	  .ResultId           (result_id),
	  .ResultLow          (Low),
	  .ResultHigh         (High),
	  .ResultTrue         (True),
	  .ResultFalse        (False),
	  .ResultChunks       (ChunkCounter),
	  .GenomeAddress_L    (Address_L),
	  .GenomeRead_L       (Read_L),
	  .GenomeData_L       (MemData_L),
	  .GenomeReady_L      (Ready_L),
	  .GenomeAddress_H    (Address_H),
	  .GenomeRead_H       (Read_H),
	  .GenomeData_H       (MemData_H),
	  .GenomeReady_H      (Ready_H),
	  .Burst_L            (Burst_L),
	  .Burst_H            (Burst_H),
	  .BurstEnd_L         (BurstEnd_L),
	  .BurstEnd_H         (BurstEnd_H),
	  .TIAddress_L        (TIAddress_L),
	  .TIRead_L           (ReadTI_L),
	  .TIData_L           (TransformedIndex_L),
	  .TIReady_L          (TIReady_L),
	  .TIAddress_H        (TIAddress_H),
	  .TIRead_H           (ReadTI_H),
	  .TIData_H           (TransformedIndex_H),
	  .TIReady_H          (TIReady_H)
    );
//===== MCGEMA CHANGE #14 END =====
```

</details>

<div dir="rtl">

### تغییر 15: شمارنده‌های جست‌وجوی دودویی حذف شدند

این‌ها سیگنال‌های `Search_*` را از داخل `LISA` می‌شمردند. آن سیگنال‌ها در FGEMA جای خود را به
`ip_start`/`ip_end` داده‌اند (فصل [Layer1.v](Layer1.md)).

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 15 (خط 284 تا 312 در tb_fgema.v)</summary>

```verilog
//===== MCGEMA CHANGE #15 : REMOVED vs GEMA (27 line(s)) — binary-search counters on LISA-internal strobes (profiling) =====
//       - GEMA had: integer Binary_L_L0 = 0;
//       - GEMA had: integer Binary_H_L0 = 0;
//       - GEMA had: integer Binary_L_L1 = 0;
//       - GEMA had: integer Binary_H_L1 = 0;
//       - GEMA had: integer Binary_L_L2 = 0;
//       - GEMA had: integer Binary_H_L2 = 0;
//       - GEMA had: 
//       - GEMA had: always @ (posedge Clk) begin
//       - GEMA had: 	if (Search_L_L0) begin
//       - GEMA had: 		Binary_L_L0 <= Binary_L_L0 + 1;
//       - GEMA had: 	end
//       - GEMA had: 	if (Search_H_L0) begin
//       - GEMA had: 		Binary_H_L0 <= Binary_H_L0 + 1;
//       - GEMA had: 	end
//       - GEMA had: 	if (Search_L_L1) begin
//       - GEMA had: 		Binary_L_L1 <= Binary_L_L1 + 1;
//       - GEMA had: 	end
//       - GEMA had: 	if (Search_H_L1) begin
//       - GEMA had: 		Binary_H_L1 <= Binary_H_L1 + 1;
//       - GEMA had: 	end
//       - GEMA had: 	if (Search_L_L2) begin
//       - GEMA had: 		Binary_L_L2 <= Binary_L_L2 + 1;
//       - GEMA had: 	end
//       - GEMA had: 	if (Search_H_L2) begin
//       - GEMA had: 		Binary_H_L2 <= Binary_H_L2 + 1;
//       - GEMA had: 	end
//       - GEMA had: end	
//===== MCGEMA CHANGE #15 END =====
```

</details>

<div dir="rtl">

### تغییر 16: فایل readها

به‌جای `Reads_21_10K_SRAM_10.txt`، فایل `InexactReads_1024_500_SRAM_2.txt` خوانده می‌شود.

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 16 (خط 340 تا 343 در tb_fgema.v)</summary>

```verilog
//===== MCGEMA CHANGE #16 START : MODIFIED vs GEMA (1 new line(s), replaces 1) — input read set: L=1024, 500 reads, 2% error =====
//       - GEMA had:     $readmemb("Reads_21_10K_SRAM_10.txt", Reads); 
    $readmemb("InexactReads_1024_500_SRAM_2.txt", Reads);
//===== MCGEMA CHANGE #16 END =====
```

</details>

<div dir="rtl">

### تغییر 17: فایل‌های log دسترسی حذف شدند

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 17 (خط 358 تا 361 در tb_fgema.v)</summary>

```verilog
//===== MCGEMA CHANGE #17 : REMOVED vs GEMA (2 line(s)) — files of GEMA's per-read memory-access log (removed) =====
//       - GEMA had:     fp16 = $fopen("MemoryAccess_L_42_500_LISA_50.txt","a");
//       - GEMA had:     fp17 = $fopen("MemoryAccess_H_42_500_LISA_50.txt","a");
//===== MCGEMA CHANGE #17 END =====
```

</details>

<div dir="rtl">

### تغییر 18: پیکربندی

- `NumOfReads = 500`
- `NumOfChunks = 49`
- `NInvalidBits = 5`

`N` (اندازه‌ی index) عوض نشده است: `24'b100110001001011001111111` همان 9,999,999 است.

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 18 (خط 364 تا 371 در tb_fgema.v)</summary>

```verilog
//===== MCGEMA CHANGE #18 START : MODIFIED vs GEMA (3 new line(s), replaces 3) — configuration for 500 reads of 1024 nt =====
//       - GEMA had:     NumOfReads   = 32'b00000000000000000000001111101000;
//       - GEMA had:     NumOfChunks  = 8'b00000001;       //   1 
//       - GEMA had:     NInvalidBits = 5'b00000;          //   0
    NumOfReads   = 32'b00000000000000000000000111110100;   // 500
    NumOfChunks  = 8'b00110001;       //  49
    NInvalidBits = 5'b00101;          //   5
//===== MCGEMA CHANGE #18 END =====
```

</details>

<div dir="rtl">

### تغییر 19: پالس `Start` حذف شد

GEMA بعد از reset یک پالس `Start` می‌داد. `MC_Top` ورودی `Start` ندارد.

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 19 (خط 373 تا 381 در tb_fgema.v)</summary>

```verilog
//===== MCGEMA CHANGE #19 : REMOVED vs GEMA (7 line(s)) — Start pulse and GEMA end-block/profiling flags; MC_Top has no Start =====
//       - GEMA had:     #(HalfPeriod*16);
//       - GEMA had:     Start          = 1'b1;
//       - GEMA had:     StartFlag      = 1;
//       - GEMA had:     MemoryAccess_L = 0;
//       - GEMA had:     MemoryAccess_H = 0;
//       - GEMA had:     #(HalfPeriod*3);
//       - GEMA had:     Start = 1'b0;
//===== MCGEMA CHANGE #19 END =====
```

</details>

<div dir="rtl">

### تغییر 20: زمان‌سنج هر layer حذف شد

این بلوک از روی `Start_L*` و `End_L*` زمان هر layer را در فایل می‌نوشت (تغییر 5 آن سیم‌ها را حذف کرد).

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 20 (خط 389 تا 437 در tb_fgema.v)</summary>

```verilog
//===== MCGEMA CHANGE #20 : REMOVED vs GEMA (47 line(s)) — per-layer timing profiler on LISA-internal strobes =====
//       - GEMA had: integer fp18,fp19,fp20,fp21,fp22,fp23,fp24,fp25;
//       - GEMA had: 
//       - GEMA had: integer counter_L0 = 0;
//       - GEMA had: integer counter_L1 = 0;
//       - GEMA had: integer counter_L2 = 0;
//       - GEMA had: integer counter_L3 = 0;
//       - GEMA had: always @ (posedge Clk) begin
//       - GEMA had: 	if (Start_L0) begin
//       - GEMA had: 		counter_L0 <= 0;
//       - GEMA had: 	end else if (End_L0) begin
//       - GEMA had: 		fp18 = $fopen("Start_L0_10.txt","a");
//       - GEMA had: 		$fdisplay(fp18,"%0d", counter_L0);
//       - GEMA had: 		$fclose(fp18);
//       - GEMA had: 	end else begin
//       - GEMA had: 		counter_L0 <= counter_L0 + 1;
//       - GEMA had: 	end
//       - GEMA had: 
//       - GEMA had: 	if (Start_L1) begin
//       - GEMA had: 		counter_L1 <= 0;
//       - GEMA had: 	end else if (End_L1) begin
//       - GEMA had: 		fp19 = $fopen("Start_L1_10.txt","a");
//       - GEMA had: 		$fdisplay(fp19,"%0d", counter_L1);
//       - GEMA had: 		$fclose(fp19);
//       - GEMA had: 	end else begin
//       - GEMA had: 		counter_L1 <= counter_L1 + 1;
//       - GEMA had: 	end
//       - GEMA had: 
//       - GEMA had: 	if (Start_L2) begin
//       - GEMA had: 		counter_L2 <= 0;
//       - GEMA had: 	end else if (End_L2) begin
//       - GEMA had: 		fp20 = $fopen("Start_L2_10.txt","a");
//       - GEMA had: 		$fdisplay(fp20,"%0d", counter_L2);
//       - GEMA had: 		$fclose(fp20);
//       - GEMA had: 	end else begin
//       - GEMA had: 		counter_L2 <= counter_L2 + 1;
//       - GEMA had: 	end
//       - GEMA had: 
//       - GEMA had: 	if (Start_L3) begin
//       - GEMA had: 		counter_L3 <= 0;
//       - GEMA had: 	end else if (End_L3) begin
//       - GEMA had: 		fp21 = $fopen("Start_L3_10.txt","a");
//       - GEMA had: 		$fdisplay(fp21,"%0d", counter_L3);
//       - GEMA had: 		$fclose(fp21);
//       - GEMA had: 	end else begin
//       - GEMA had: 		counter_L3 <= counter_L3 +1;
//       - GEMA had: 	end
//       - GEMA had: end
//===== MCGEMA CHANGE #20 END =====
```

</details>

<div dir="rtl">

### تغییر 21: بلوک پایانی GEMA جای خود را به watchdog داد

GEMA با `Done` تک‌هسته می‌ایستاد و چند فایل زمان‌سنجی می‌نوشت. FGEMA در نویسنده‌ی جواب می‌ایستد (تغییر
26). اینجا فقط یک watchdog مانده است:

- `quiet` تعداد کلاک‌ها از آخرین جواب است.
- هر بار `produced` عوض شود، `quiet` صفر می‌شود.
- اگر `quiet` از 20000 بیشتر شود: `FATAL` و `$stop`.

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 21 (خط 440 تا 528 در tb_fgema.v)</summary>

```verilog
//===== MCGEMA CHANGE #21 START : MODIFIED vs GEMA (17 new line(s), replaces 70) — GEMA's end block (stop on Done, per-read profiling files) replaced by a minimal stall watchdog =====
//       - GEMA had: always @ (posedge Clk) begin
//       - GEMA had: 
//       - GEMA had: if(StartFlag) begin
//       - GEMA had: 	if(~Done) begin
//       - GEMA had: 		if(Finish) begin
//       - GEMA had: 			fp2 = $fopen("ClockCycles_21_10K_SRAM_10.txt","a");
//       - GEMA had: 			$fdisplay(fp2,"%0d", counter);
//       - GEMA had: 			$fclose(fp2);
//       - GEMA had: 			counter = 0;
//       - GEMA had: 
//       - GEMA had: 			fp7 = $fopen("NumOfProcessedChunks_42_500_LISA_50.txt","a");
//       - GEMA had: 			$fdisplay(fp7,"%0d", r);
//       - GEMA had: 			$fclose(fp7);
//       - GEMA had: 
//       - GEMA had: 			fp8 = $fopen("MemCyclesCnt_L_42_500_LISA_50.txt","a");
//       - GEMA had: 			$fdisplay(fp8,"%0d", MemCyclesCnt_L);
//       - GEMA had: 			$fclose(fp8);
//       - GEMA had: 			MemCyclesCnt_L = 0;
//       - GEMA had: 
//       - GEMA had: 			fp9 = $fopen("MemCyclesCnt_H_42_500_LISA_50.txt","a");
//       - GEMA had: 			$fdisplay(fp9,"%0d", MemCyclesCnt_H);
//       - GEMA had: 			$fclose(fp9);
//       - GEMA had: 			MemCyclesCnt_H = 0;
//       - GEMA had: 
//       - GEMA had: 			fp10 = $fopen("CPOCyclesCnt_L_42_500_LISA_50.txt","a");
//       - GEMA had: 			$fdisplay(fp10,"%0d", CPOCyclesCnt_L);
//       - GEMA had: 			$fclose(fp10);
//       - GEMA had: 			CPOCyclesCnt_L = 0;
//       - GEMA had: 
//       - GEMA had: 			fp11 = $fopen("CPOCyclesCnt_H_42_500_LISA_50.txt","a");
//       - GEMA had: 			$fdisplay(fp11,"%0d", CPOCyclesCnt_H);
//       - GEMA had: 			$fclose(fp11);
//       - GEMA had: 			CPOCyclesCnt_H = 0;
//       - GEMA had: 
//       - GEMA had: 			fp12 = $fopen("IPBWTCyclesCnt_L_42_500_LISA_50.txt","a");
//       - GEMA had: 			$fdisplay(fp12,"%0d", IPBWTCyclesCnt_L);
//       - GEMA had: 			$fclose(fp12);
//       - GEMA had: 			IPBWTCyclesCnt_L = 0;
//       - GEMA had: 
//       - GEMA had: 			fp13 = $fopen("IPBWTCyclesCnt_H_42_500_LISA_50.txt","a");
//       - GEMA had: 			$fdisplay(fp13,"%0d", IPBWTCyclesCnt_H);
//       - GEMA had: 			$fclose(fp13);
//       - GEMA had: 			IPBWTCyclesCnt_H = 0;
//       - GEMA had: 
//       - GEMA had: 			fp14 = $fopen("TICyclesCnt_L_42_500_LISA_50.txt","a");
//       - GEMA had: 			$fdisplay(fp14,"%0d", TICyclesCnt_L);
//       - GEMA had: 			$fclose(fp14);
//       - GEMA had: 			TICyclesCnt_L = 0;
//       - GEMA had: 
//       - GEMA had: 			fp15 = $fopen("TICyclesCnt_H_42_500_LISA_50.txt","a");
//       - GEMA had: 			$fdisplay(fp15,"%0d", TICyclesCnt_H);
//       - GEMA had: 			$fclose(fp15);
//       - GEMA had: 			TICyclesCnt_H = 0;
//       - GEMA had: 
//       - GEMA had: 			$fdisplay(fp16,"0");
//       - GEMA had: 			$fdisplay(fp17,"0");
//       - GEMA had: 		end
//       - GEMA had: 		else begin
//       - GEMA had: 			counter = counter + 1;
//       - GEMA had: 		end
//       - GEMA had: 		end
//       - GEMA had: 		else begin
//       - GEMA had: 			$fclose(fp16);
//       - GEMA had: 			$fclose(fp17);
//       - GEMA had: 			$stop;
//       - GEMA had: 		end
//       - GEMA had: 
//       - GEMA had: 	end
//       - GEMA had: 
//       - GEMA had: end
// End of simulation: GEMA stopped on its one core's Done; FGEMA stops in the result
// writer below once all NReads results are back, printing ccc (clocks from time 0).
// No-progress watchdog: FATAL instead of a silent hang if results stop coming.
integer last_produced = 0;
integer quiet         = 0;    // clocks since the last result
always @ (posedge Clk) begin
	if (produced != last_produced) begin
		last_produced <= produced;
		quiet         <= 0;
	end
	else
		quiet <= quiet + 1;
	if (quiet > 20000) begin
		$display("FATAL: no-progress stall (%0d results)", produced);
		$stop;
	end
end
//===== MCGEMA CHANGE #21 END =====
```

</details>

<div dir="rtl">

### تغییر 22: feed جدید با valid/ready

feed GEMA با لبه‌ی `InputDataReceived` و `Finish` کار می‌کرد، چون فقط یک هسته بود. feed تازه یک دست‌دادن
ساده‌ی valid/ready است. سه بخش دارد:

**الف) پیکربندی:** `cfg_valid` را بالا نگه می‌دارد تا `MC_Top` با `cfg_ready` آن را بپذیرد. بعد
`cfg_done = 1`.

**ب) داده:** `InputDataReady` (همان `FillValid`) وقتی بالاست که reset تمام شده، پیکربندی پذیرفته شده، و هنوز
read باقی مانده است (`i < NR`). `InputData` chunk شماره‌ی `j` از read شماره‌ی `i` است و دقیقاً مثل GEMA بریده
می‌شود:

</div>

```verilog
(ch == 0) ? {Reads[i][(KMer_Size-NInvalid)*2-1:0],{(NInvalid*2){1'b0}}}
          : Reads[i][ch*KMer_Size*2-1+(KMer_Size-NInvalid)*2 -: KMer_Size*2];
```

<div dir="rtl">

**ج) جلو رفتن:** فقط وقتی هر دو `InputDataReady` و `InputDataReceived` (همان `FillReady`) بالا باشند، یک
انتقال انجام شده است:

1. اگر chunk آخر read بود (`j + FEEDW >= NoC`): `j = 0` و `i` یکی زیاد می‌شود.
2. وگرنه: `j` به اندازه‌ی `FEEDW` جلو می‌رود.

مثال با `FEEDW = 1`: chunkهای 0 تا 48 از read 0، بعد chunk 0 از read 1، و همین‌طور تا read 499.

`MC_Top` خودش تصمیم می‌گیرد هر chunk به buffer کدام هسته برود. testbench فقط به ترتیب می‌دهد.

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 22 (خط 530 تا 632 در tb_fgema.v)</summary>

```verilog
//===== MCGEMA CHANGE #22 START : MODIFIED vs GEMA (43 new line(s), replaces 58) — read feed: valid/ready handshake to MC_Top instead of GEMA's Finish/InputDataReceived feed =====
//       - GEMA had: always @ (posedge Finish or posedge Reset)
//       - GEMA had: begin
//       - GEMA had: 	if (Reset) begin
//       - GEMA had: 		Read_Reg = Reads[0];
//       - GEMA had: 		TempReg = Reads[1][(KMer_Size-NInvalid)*2-1:0];
//       - GEMA had: 		i = 1;
//       - GEMA had: 	end
//       - GEMA had: 	else begin
//       - GEMA had: 		if(i>NR) begin
//       - GEMA had: 			$fclose(fp16);
//       - GEMA had: 			$fclose(fp17);
//       - GEMA had: 			$stop;
//       - GEMA had: 		end
//       - GEMA had: 		else begin
//       - GEMA had: 			Read_Reg = Reads[i];
//       - GEMA had: 			TempReg = Reads[i+1][(KMer_Size-NInvalid)*2-1:0];
//       - GEMA had: 			i=i+1;
//       - GEMA had: 		end
//       - GEMA had: 	end
//       - GEMA had: end
//       - GEMA had: 
//       - GEMA had: 
//       - GEMA had: always @ (posedge InputDataReceived, posedge Reset, posedge False) begin
//       - GEMA had: InputDataReady <= 1'b0;
//       - GEMA had: if(Reset) begin
//       - GEMA had: 	InputData      <= {Reads[0][(KMer_Size-NInvalid)*2-1:0],{(NInvalid*2){1'b0}}};
//       - GEMA had: 	InputDataReady <= 1'b1;
//       - GEMA had: 	r = j;
//       - GEMA had: 	j = 1;
//       - GEMA had: end
//       - GEMA had: else if(False) begin
//       - GEMA had: 	InputData      <= {TempReg,{(NInvalid*2){1'b0}}};
//       - GEMA had: 	InputDataReady <= 1'b1;
//       - GEMA had: 	r = j;
//       - GEMA had: 	j = 1;
//       - GEMA had: end
//       - GEMA had: else begin
//       - GEMA had: 	if((j>=NoC)&(~Finish)) begin
//       - GEMA had: 		InputData      <= {Reads[i][(KMer_Size-NInvalid)*2-1:0],{(NInvalid*2){1'b0}}};
//       - GEMA had: 		InputDataReady <= 1'b1;
//       - GEMA had: 		r = j;
//       - GEMA had: 		j = 1;
//       - GEMA had: 	end
//       - GEMA had: 	else if((j>=NoC)&(Finish)) begin
//       - GEMA had: 		InputData      <= {TempReg,{(NInvalid*2){1'b0}}};
//       - GEMA had: 		InputDataReady <= 1'b1;
//       - GEMA had: 		r = j;
//       - GEMA had: 		j = 1;
//       - GEMA had: 	end
//       - GEMA had: 	else begin
//       - GEMA had: 		//InputData = Read_Reg[j*KMer_Size*2-1+(KMer_Size-NInvalid)*2:(j-1)*KMer_Size*2+(KMer_Size-NInvalid)*2];
//       - GEMA had: 		InputData      <= Read_Reg[j*KMer_Size*2-1+(KMer_Size-NInvalid)*2 -: KMer_Size*2];
//       - GEMA had: 		InputDataReady <= 1'b1;
//       - GEMA had: 		r = j;
//       - GEMA had: 		j = j + 1;
//       - GEMA had: 	end
//       - GEMA had: end
//       - GEMA had: end
// FGEMA read feed (valid/ready to MC_Top). MC_Top chooses the core buffer; the feed
// presents chunks j..j+FEEDW-1 of read i and advances only on an accepted transfer.
// Chunk 0 and chunk j>0 are cut from Reads exactly as GEMA's feed cut them; lanes past
// the read's last chunk are zero. NumOfChunks is handed over once, before the first chunk.
always @ (posedge Clk) begin
	if (Reset) begin
		cfg_valid <= 1'b0;
		cfg_done  <= 1'b0;
	end
	else if (!cfg_done) begin
		if (cfg_valid && cfg_ready) begin   // accepted on this edge
			cfg_valid <= 1'b0;
			cfg_done  <= 1'b1;
		end
		else
			cfg_valid <= 1'b1;            // held until MC_Top takes it
	end
end

assign InputDataReady = !Reset && cfg_done && (i < NR);

genvar fl;
generate
	for (fl = 0; fl < FEEDW; fl = fl + 1) begin : feed_lane
		wire        in_read = (j + fl) < NoC;
		wire [31:0] ch      = in_read ? (j + fl) : 0;
		assign InputData[fl*DW +: DW] = !in_read ? {DW{1'b0}}
			: (ch == 0) ? {Reads[i][(KMer_Size-NInvalid)*2-1:0],{(NInvalid*2){1'b0}}}
			: Reads[i][ch*KMer_Size*2-1+(KMer_Size-NInvalid)*2 -: KMer_Size*2];
	end
endgenerate

always @ (posedge Clk) begin
	if (InputDataReady && InputDataReceived) begin
		if (j + FEEDW >= NoC) begin
			j <= 0;
			i <= i + 1;
		end
		else begin
			j <= j + FEEDW;
		end
	end
end
//===== MCGEMA CHANGE #22 END =====
```

</details>

<div dir="rtl">

### تغییر 23: زمان‌سنجی memory برای هر read حذف شد

117 خط که دسترسی‌های memory هر read را می‌شمردند و در `Finish` تک‌هسته گزارش می‌دادند. `MC_Top` آن `Finish`
تک‌هسته را ندارد.

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 23 (خط 646 تا 764 در tb_fgema.v)</summary>

```verilog
//===== MCGEMA CHANGE #23 : REMOVED vs GEMA (117 line(s)) — GEMA's per-read memory profiling (cycle counters, MemoryAccess log); reported at the one core's Finish, which MC_Top does not have =====
//       - GEMA had: always @ (MemoryAccess_L) begin
//       - GEMA had: 	if(counter!=0) begin
//       - GEMA had: 		$fdisplay(fp16,"%0d", counter);
//       - GEMA had: 	end
//       - GEMA had: end
//       - GEMA had: 
//       - GEMA had: always @ (MemoryAccess_H) begin
//       - GEMA had: 	if(counter!=0) begin
//       - GEMA had: 		$fdisplay(fp17,"%0d", counter);
//       - GEMA had: 	end
//       - GEMA had: end
//       - GEMA had: 
//       - GEMA had: always @ (posedge Clk) begin
//       - GEMA had: 	if(Read_L) begin
//       - GEMA had: 		MemFlag_L = 1;
//       - GEMA had: 		if(Address_L[MIW]) begin
//       - GEMA had: 			if((~Burst_L)||((BurstCounter_L>8)&&(~BurstEnd_L))) begin
//       - GEMA had: 				CPOCyclesCnt_L  = CPOCyclesCnt_L + 1;
//       - GEMA had: 				MemCyclesCnt_L  = MemCyclesCnt_L + 1;
//       - GEMA had: 				MemoryAccess_L <= ~MemoryAccess_L;
//       - GEMA had: 			end
//       - GEMA had: 		end
//       - GEMA had: 		else begin
//       - GEMA had: 			IPBWTCyclesCnt_L = IPBWTCyclesCnt_L + 1;
//       - GEMA had: 			MemCyclesCnt_L   = MemCyclesCnt_L + 1;
//       - GEMA had: 			MemoryAccess_L  <= ~MemoryAccess_L;
//       - GEMA had: 		end
//       - GEMA had: 	end
//       - GEMA had: 	else if(Ready_L)
//       - GEMA had: 		MemFlag_L = 0;
//       - GEMA had: 	else if(MemFlag_L==1) begin
//       - GEMA had: 		MemCyclesCnt_L  = MemCyclesCnt_L + 1;
//       - GEMA had: 		MemoryAccess_L <= ~MemoryAccess_L;
//       - GEMA had: 		if(Address_L[MIW])
//       - GEMA had: 			CPOCyclesCnt_L = CPOCyclesCnt_L + 1;
//       - GEMA had: 		else
//       - GEMA had: 			IPBWTCyclesCnt_L = IPBWTCyclesCnt_L + 1;
//       - GEMA had: 	end
//       - GEMA had: 	else begin
//       - GEMA had: 		CPOCyclesCnt_L   = CPOCyclesCnt_L;
//       - GEMA had: 		IPBWTCyclesCnt_L = IPBWTCyclesCnt_L;
//       - GEMA had: 		MemCyclesCnt_L   = MemCyclesCnt_L;
//       - GEMA had: 	end
//       - GEMA had: end
//       - GEMA had: 
//       - GEMA had: always @ (posedge Clk) begin
//       - GEMA had: 	if(Read_H) begin
//       - GEMA had: 		MemFlag_H = 1;
//       - GEMA had: 		if(Address_H[MIW]) begin
//       - GEMA had: 			if((~Burst_H)||((BurstCounter_H>8)&&(~BurstEnd_H))) begin
//       - GEMA had: 				CPOCyclesCnt_H  = CPOCyclesCnt_H + 1;
//       - GEMA had: 				MemCyclesCnt_H  = MemCyclesCnt_H + 1;
//       - GEMA had: 				MemoryAccess_H <= ~MemoryAccess_H;
//       - GEMA had: 			end
//       - GEMA had: 		end
//       - GEMA had: 		else begin
//       - GEMA had: 			IPBWTCyclesCnt_H = IPBWTCyclesCnt_H + 1;
//       - GEMA had: 			MemCyclesCnt_H   = MemCyclesCnt_H + 1;
//       - GEMA had: 			MemoryAccess_H  <= ~MemoryAccess_H;
//       - GEMA had: 		end
//       - GEMA had: 	end
//       - GEMA had: 	else if(Ready_H)
//       - GEMA had: 		MemFlag_H = 0;
//       - GEMA had: 	else if(MemFlag_H==1) begin
//       - GEMA had: 		MemCyclesCnt_H  = MemCyclesCnt_H + 1;
//       - GEMA had: 		MemoryAccess_H <= ~MemoryAccess_H;
//       - GEMA had: 		if(Address_H[MIW])
//       - GEMA had: 			CPOCyclesCnt_H = CPOCyclesCnt_H + 1;
//       - GEMA had: 		else
//       - GEMA had: 			IPBWTCyclesCnt_H = IPBWTCyclesCnt_H + 1;
//       - GEMA had: 	end
//       - GEMA had: 	else begin
//       - GEMA had: 		CPOCyclesCnt_H   = CPOCyclesCnt_H;
//       - GEMA had: 		IPBWTCyclesCnt_H = IPBWTCyclesCnt_H;
//       - GEMA had: 		MemCyclesCnt_H   = MemCyclesCnt_H;
//       - GEMA had: 	end
//       - GEMA had: end
//       - GEMA had: 
//       - GEMA had: always @ (posedge Clk) begin
//       - GEMA had: 	if(ReadTI_L) begin
//       - GEMA had: 		TICyclesCnt_L   = TICyclesCnt_L + 1;
//       - GEMA had: 		MemCyclesCnt_L  = MemCyclesCnt_L + 1;
//       - GEMA had: 		MemoryAccess_L <= ~MemoryAccess_L;
//       - GEMA had: 		TIFlag_L        = 1;
//       - GEMA had: 	end
//       - GEMA had: 	else if(TIReady_L)
//       - GEMA had: 		TIFlag_L = 0;
//       - GEMA had: 	else if(TIFlag_L==1) begin
//       - GEMA had: 		TICyclesCnt_L   = TICyclesCnt_L + 1;
//       - GEMA had: 		MemCyclesCnt_L  = MemCyclesCnt_L + 1;
//       - GEMA had: 		MemoryAccess_L <= ~MemoryAccess_L;
//       - GEMA had: 	end
//       - GEMA had: 	else begin
//       - GEMA had: 		TICyclesCnt_L   = TICyclesCnt_L;
//       - GEMA had: 		MemCyclesCnt_L  = MemCyclesCnt_L;
//       - GEMA had: 	end
//       - GEMA had: end
//       - GEMA had: 
//       - GEMA had: always @ (posedge Clk) begin
//       - GEMA had: 	if(ReadTI_H) begin
//       - GEMA had: 		TICyclesCnt_H   = TICyclesCnt_H + 1;
//       - GEMA had: 		MemCyclesCnt_H  = MemCyclesCnt_H + 1;
//       - GEMA had: 		MemoryAccess_H <= ~MemoryAccess_H;
//       - GEMA had: 		TIFlag_H        = 1;
//       - GEMA had: 	end
//       - GEMA had: 	else if(TIReady_H)
//       - GEMA had: 		TIFlag_H = 0;
//       - GEMA had: 	else if(TIFlag_H==1) begin
//       - GEMA had: 		TICyclesCnt_H   = TICyclesCnt_H + 1;
//       - GEMA had: 		MemCyclesCnt_H  = MemCyclesCnt_H + 1;
//       - GEMA had: 		MemoryAccess_H <= ~MemoryAccess_H;
//       - GEMA had: 	end
//       - GEMA had: 	else begin
//       - GEMA had: 		TICyclesCnt_H   = TICyclesCnt_H;
//       - GEMA had: 		MemCyclesCnt_H  = MemCyclesCnt_H;
//       - GEMA had: 	end
//       - GEMA had: end
//===== MCGEMA CHANGE #23 END =====
```

</details>

<div dir="rtl">

### تغییر 24: یک جواب در هر کلاک

GEMA با `@(posedge Finish)` می‌نوشت. با چند هسته، جواب‌ها ممکن است پشت سر هم بیایند و `Finish` چند کلاک
پیاپی `1` بماند. پس حالا در **هر** لبه‌ی کلاک که `Finish = 1` است، یک جواب نوشته می‌شود.

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 24 (خط 1062 تا 1065 در tb_fgema.v)</summary>

```verilog
//===== MCGEMA CHANGE #24 START : MODIFIED vs GEMA (1 new line(s), replaces 1) — one result per clock with result_valid high (results can come back to back) =====
//       - GEMA had: always @(posedge Finish)
always @ (posedge Clk) if (Finish)
//===== MCGEMA CHANGE #24 END =====
```

</details>

<div dir="rtl">

### تغییر 25: اسم فایل خروجی

اسم فایل از مجموعه‌ی read پیروی می‌کند: `GenomePosition_Results_1024_500_LISA_2.txt`.

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 25 (خط 1067 تا 1070 در tb_fgema.v)</summary>

```verilog
//===== MCGEMA CHANGE #25 START : MODIFIED vs GEMA (1 new line(s), replaces 1) — output file name follows the read set =====
//       - GEMA had: 	fp1 = $fopen("GenomePosition_Results_42_500_LISA_50.txt","a");
	fp1 = $fopen("GenomePosition_Results_1024_500_LISA_2.txt","a");
//===== MCGEMA CHANGE #25 END =====
```

</details>

<div dir="rtl">

### تغییر 26: فایل جواب با شماره‌ی read، و پایان

چهار فایل جدای GEMA (`Low`، `High`، `ValidityData`، `ChunkCounter`) حذف شدند. یک فایل آمد که هر خطش با
شماره‌ی read شروع می‌شود. مثلاً:

</div>

```text
0 Low = 5078458      High = 5078458        False = 0      True = 1
```

<div dir="rtl">

بعد از 500 جواب، `ALL PASS` چاپ می‌شود و شبیه‌سازی می‌ایستد.

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 26 (خط 1074 تا 1098 در tb_fgema.v)</summary>

```verilog
//===== MCGEMA CHANGE #26 START : MODIFIED vs GEMA (8 new line(s), replaces 15) — per-read result file (read number first) for the compare; stop when all results are back =====
//       - GEMA had: 	fp3 = $fopen("Low_42_500_LISA_50.txt","a");
//       - GEMA had:         $fdisplay(fp3,"%0d",Low);
//       - GEMA had: 	$fclose(fp3);
//       - GEMA had: 
//       - GEMA had:         fp5 = $fopen("High_42_500_LISA_50.txt","a");
//       - GEMA had: 	$fdisplay(fp5,"%0d",High);
//       - GEMA had: 	$fclose(fp5);
//       - GEMA had: 	
//       - GEMA had: 	fp4 = $fopen("ValidityData_42_500_LISA_50.txt","a");
//       - GEMA had: 	$fdisplay(fp4,"%0d",True);
//       - GEMA had: 	$fclose(fp4);
//       - GEMA had: 	
//       - GEMA had: 	fp6 = $fopen("ChunkCounter_42_500_50.txt","a");
//       - GEMA had: 	$fdisplay(fp6,"%0d", ChunkCounter);
//       - GEMA had: 	$fclose(fp6);
	fp2 = $fopen("ReadId_Results_1024_500_LISA_2.txt","a");
	$fdisplay(fp2,"%0d Low = %0d      High = %0d        False = %0d      True = %0d", result_id, Low, High, False, True);
	$fclose(fp2);
	produced = produced + 1;
	if (produced >= NReads) begin
		$display("ALL PASS  (%0d results, %0d clocks)", produced, ccc);
		$stop;
	end
//===== MCGEMA CHANGE #26 END =====
```

</details>

<div dir="rtl">

## ۶. اسکریپت‌ها

### `run_sim.sh`: اجرای کامل

</div>

```text
./sim/run_sim.sh            # MC_Top with its debug outputs
./sim/run_sim.sh nodebug    # MC_Top with MCGEMA_NO_DEBUG_PORTS (same RTL as impl/build.sh)
```

<div dir="rtl">

قدم‌ها:

1. اگر `data/unpacked/SRAM_10M.txt` نیست، `data/unpack.sh` را اجرا می‌کند.
2. `sim/gcc14.sh` را `source` می‌کند (پایین‌تر).
3. پوشه‌ی `run_<variant>/` را پاک و دوباره می‌سازد.
4. فایل‌های داده و فایل‌های `.mif` را با `ln -s` به آن پوشه می‌آورد، چون testbench و memoryها آن‌ها را با اسم
   باز می‌کنند.
5. با `fuse` همه‌ی فایل‌های `fgema.prj` را compile می‌کند (با کتابخانه‌های `xilinxcorelib_ver` و
   `unisims_ver`) و `fgema_sim.exe` می‌سازد.
6. شبیه‌سازی را با `isim_run.tcl` اجرا می‌کند. خروجی در `sim.out` است.
7. خط `ALL PASS` را نشان می‌دهد و `check_results.py` را صدا می‌زند.

گزینه‌ی `nodebug` همان `MCGEMA_NO_DEBUG_PORTS` را تعریف می‌کند که `impl/build.sh` تعریف می‌کند. پس همان RTL
که روی FPGA ساخته می‌شود، آزمایش می‌شود.

</div>

<details>
<summary dir="rtl">کد دقیق run_sim.sh (خط 1 تا 37)</summary>

```bash
#!/usr/bin/env bash
# run_sim.sh -- behavioural simulation of FGEMA (NC = 4) with ISim, ISE 14.7.
#
#   ./sim/run_sim.sh            MC_Top with its debug outputs (the default build)
#   ./sim/run_sim.sh nodebug    MC_Top compiled with MCGEMA_NO_DEBUG_PORTS, the
#                               same RTL that impl/build.sh implements
#
# Input: L = 1024, 2% errors, 500 reads (data/, unpacked on first use).
# The testbench prints "ALL PASS (500 results, <clocks> clocks)" once every read
# has a result; sim/check_results.py then compares each read with GEMA's own
# output (sim/expected_L1024_500_2.txt). Output goes to run_<variant>/.
# Needs ISE 14.7 at /opt/Xilinx/14.7/ISE_DS (edit ISE= below otherwise).
set -euo pipefail
ISE=/opt/Xilinx/14.7/ISE_DS/settings64.sh
VARIANT=${1:-debug}
ROOT=$(cd "$(dirname "$0")/.." && pwd)
case "$VARIANT" in
    debug)   DEF="" ;;
    nodebug) DEF="-d MCGEMA_NO_DEBUG_PORTS" ;;
    *) echo "usage: $0 [debug|nodebug]" >&2; exit 2 ;;
esac
[ -f "$ROOT/data/unpacked/SRAM_10M.txt" ] || "$ROOT/data/unpack.sh"

. "$ROOT/sim/gcc14.sh"     # GCC >= 14: see that file

RUN=$ROOT/run_$VARIANT
rm -rf "$RUN" && mkdir -p "$RUN" && cd "$RUN"
ln -s "$ROOT"/data/unpacked/* .     # memory images and reads, opened by name
ln -s "$ROOT"/sim/ip/*.mif .        # ROM contents of the layer IP cores

bash -c "source $ISE >/dev/null && \
  fuse -intstyle ise $DEF -prj ../sim/fgema.prj -L xilinxcorelib_ver -L unisims_ver \
       -o fgema_sim.exe work.tb_fgema > fuse.log 2>&1 && \
  ./fgema_sim.exe -tclbatch ../sim/isim_run.tcl > sim.out 2>&1"

grep "ALL PASS" sim.out
python3 "$ROOT/sim/check_results.py" "$ROOT/sim/expected_L1024_500_2.txt" ReadId_Results_1024_500_LISA_2.txt
```

</details>

<div dir="rtl">

### `fgema.prj` و `isim_run.tcl`

`fgema.prj` فهرست فایل‌هایی است که `fuse` compile می‌کند: 16 فایل هسته‌ی GEMA از `rtl/`، 11 فایل `MC_*`،
11 مدل memory از `sim/ip/`، و خود `tb_fgema.v`. روی هم 39 خط.

`isim_run.tcl` فقط دو دستور دارد: تا آخر اجرا کن (`run all`)، بعد خارج شو (`quit`). شبیه‌سازی با `$stop`
خود testbench تمام می‌شود.

</div>

<details>
<summary dir="rtl">کد دقیق fgema.prj (خط 1 تا 39)</summary>

```text
verilog work "../rtl/LISA.v"
verilog work "../rtl/LISA_Controller.v"
verilog work "../rtl/LISA_Datapath.v"
verilog work "../rtl/Layer0.v"
verilog work "../rtl/Layer1.v"
verilog work "../rtl/Layer2.v"
verilog work "../rtl/Layer3.v"
verilog work "../rtl/MemRangeDetermination_L3.v"
verilog work "../rtl/MemRangeDetrmination.v"
verilog work "../rtl/MemoryController.v"
verilog work "../rtl/Prediction.v"
verilog work "../rtl/PredictionBlock.v"
verilog work "../rtl/PredictionCorrection.v"
verilog work "../rtl/PredictionCorrection_L3.v"
verilog work "../rtl/ReadChunkHandling.v"
verilog work "../rtl/RightMost.v"
verilog work "../rtl/MC_Buffer.v"
verilog work "../rtl/MC_LaneJoin.v"
verilog work "../rtl/MC_LayerArbiter.v"
verilog work "../rtl/MC_Mux.v"
verilog work "../rtl/MC_Port.v"
verilog work "../rtl/MC_PortPool.v"
verilog work "../rtl/MC_Queue.v"
verilog work "../rtl/MC_Result.v"
verilog work "../rtl/MC_Scheduler.v"
verilog work "../rtl/MC_Start.v"
verilog work "../rtl/MC_Top.v"
verilog work "../sim/ip/Layer0_DataStructure.v"
verilog work "../sim/ip/Layer1_Coeff_B.v"
verilog work "../sim/ip/Layer1_Coeff_M.v"
verilog work "../sim/ip/Layer1_DataStructure.v"
verilog work "../sim/ip/Layer2_Coeff_B.v"
verilog work "../sim/ip/Layer2_Coeff_M.v"
verilog work "../sim/ip/Layer2_DataStructure.v"
verilog work "../sim/ip/Layer3_Array_H.v"
verilog work "../sim/ip/Layer3_Array_L.v"
verilog work "../sim/ip/Layer3_Coeff_B.v"
verilog work "../sim/ip/Layer3_Coeff_M.v"
verilog work "../sim/tb_fgema.v"
```

</details>

<div dir="rtl">

</div>

<details>
<summary dir="rtl">کد دقیق isim_run.tcl (خط 1 تا 2)</summary>

```text
run all
quit
```

</details>

<div dir="rtl">

### `gcc14.sh`: یک وصله برای GCC تازه

ISim 14.7 کد C می‌سازد و با `/usr/bin/gcc` compile می‌کند. آن کد C تابع‌ها را بدون اعلام قبلی صدا می‌زند. از
GCC 14 به بعد این خطاست. اگر GCC نسخه‌ی 14 یا بالاتر باشد، این اسکریپت یک wrapper کوچک برای `cc1` می‌سازد
که `-fpermissive -w` اضافه کند، و `GCC_EXEC_PREFIX` را به آن نشان می‌دهد. به گفته‌ی توضیح فایل، طرح و
نتیجه‌ها عوض نمی‌شوند.

</div>

<details>
<summary dir="rtl">کد دقیق gcc14.sh (خط 1 تا 18)</summary>

```bash
# gcc14.sh -- sourced by the simulation scripts (needs ROOT = package root).
# ISim 14.7 compiles generated C with /usr/bin/gcc, and that C uses implicit
# function declarations, an error from GCC 14 on. With GCC >= 14 a small wrapper
# adds -fpermissive to the compiler proper (through GCC_EXEC_PREFIX, nothing else
# changes). The simulated design and its results are not affected.
GMAJ=$(/usr/bin/gcc -dumpversion 2>/dev/null | cut -d. -f1)
if [ "${GMAJ:-0}" -ge 14 ] 2>/dev/null; then
    SH=$ROOT/run_gccshim; GV=$(/usr/bin/gcc -dumpversion | cut -d. -f1); GM=$(/usr/bin/gcc -dumpmachine)
    LX=$(dirname "$(/usr/bin/gcc -print-prog-name=cc1)")
    if [ ! -x "$SH/libexec/gcc/$GM/$GV/cc1" ]; then
        mkdir -p "$SH/lib/gcc/$GM" "$SH/libexec/gcc/$GM/$GV"
        ln -sfn "$(dirname "$(/usr/bin/gcc -print-libgcc-file-name)")" "$SH/lib/gcc/$GM/$GV"
        for f in "$LX"/*; do [ "$(basename "$f")" = cc1 ] || ln -sf "$f" "$SH/libexec/gcc/$GM/$GV/"; done
        printf '#!/bin/sh\nexec %s/cc1 "$@" -fpermissive -w\n' "$LX" > "$SH/libexec/gcc/$GM/$GV/cc1"
        chmod +x "$SH/libexec/gcc/$GM/$GV/cc1"
    fi
    export GCC_EXEC_PREFIX=$SH/lib/gcc/
fi
```

</details>

<div dir="rtl">

### `check_results.py` و `expected_L1024_500_2.txt`: مقایسه با GEMA

`expected_L1024_500_2.txt` جواب خود GEMA برای همین 500 read است. هر خط پنج ستون دارد:

</div>

```text
read_id true false low high
0 1 0 5078458 5078458
```

<div dir="rtl">

اگر GEMA readی را پیدا نکرده باشد، به‌جای `low` و `high` علامت `-` آمده است.

`check_results.py` برای هر read این را بررسی می‌کند:

1. آیا جواب این read در فایل testbench هست؟
2. آیا `true` و `false` یکی هستند؟
3. اگر `true = 1`، آیا `low` و `high` هم یکی هستند؟ (برای read پیدانشده فقط دو پرچم مهم‌اند.)

بعد یک خط خلاصه چاپ می‌کند: تعداد read، جواب، پیداشده، پیدانشده و ناجور. اگر همه درست باشند،
`PASS: every read agrees with GEMA` و خروج با کد 0. وگرنه `FAIL` با شماره‌ی 10 read اول ناجور، و کد 1.

</div>

<details>
<summary dir="rtl">کد دقیق check_results.py (خط 1 تا 39)</summary>

```python
#!/usr/bin/env python3
"""Compare FGEMA's per-read results with GEMA's own output.

usage: check_results.py EXPECTED READID_RESULTS

EXPECTED lines are "read_id true false low high" as GEMA produced them; a read
GEMA did not map has "-" for low and high, so only its true/false flags count.
READID_RESULTS is the testbench's ReadId_Results_*.txt (one line per read, in
finish order). Exits 0 only if every read is present and agrees.
"""
import re
import sys

exp = {}
for line in open(sys.argv[1]):
    rid, t, f, lo, hi = line.split()
    exp[int(rid)] = (int(t), int(f), lo, hi)

got = {}
pat = re.compile(r"\s*(\d+)\s+Low = (\d+)\s+High = (\d+)\s+False = (\d+)\s+True = (\d+)")
for line in open(sys.argv[2]):
    m = pat.match(line)
    if m:
        rid, lo, hi, f, t = m.groups()
        got[int(rid)] = (int(t), int(f), lo, hi)

bad = []
for rid, (t, f, lo, hi) in sorted(exp.items()):
    g = got.get(rid)
    if g is None or g[:2] != (t, f) or (t == 1 and g[2:] != (lo, hi)):
        bad.append(rid)

mapped = sum(e[0] for e in exp.values())
print("reads %d, results %d, mapped %d, unmapped %d, mismatches %d"
      % (len(exp), len(got), mapped, len(exp) - mapped, len(bad)))
if bad or len(got) != len(exp):
    print("FAIL: first mismatching read ids: %s" % bad[:10])
    sys.exit(1)
print("PASS: every read agrees with GEMA")
```

</details>

<div dir="rtl">

### `sim/ip/`: مدل رفتاری memoryها

اینجا همان ۱۱ memory فصل [Build](Build.md) هستند، ولی به شکل wrapperهای CoreGen که `BLK_MEM_GEN_V7_3` را از
کتابخانه‌ی `xilinxcorelib_ver` صدا می‌زنند. محتوای هر ROM از فایل `.mif` هم‌نامش خوانده می‌شود.

| memory | نوع (`C_MEM_TYPE`) | عمق | عرض | محتوا |
|---|---|---|---|---|
| `Layer0_DataStructure` | 4 (ROM دو-port) | 341 | 66 | `.mif` |
| `Layer1_Coeff_M` / `_B` | 4 | 341 | 88 / 61 | `.mif` |
| `Layer1_DataStructure` | 4 | 6659 | 66 | `.mif` |
| `Layer2_Coeff_M` / `_B` | 4 | 6659 | 88 / 67 | `.mif` |
| `Layer2_DataStructure` | 4 | 69826 | 66 | `.mif` |
| `Layer3_Coeff_M` / `_B` | 4 | 69826 | 88 / 74 | `.mif` |
| `Layer3_Array_L` / `_H` | 0 (RAM یک-port) | 256 | 66 | ندارد (خالی شروع می‌شود) |

مثال: بخش parameterهای `Layer0_DataStructure`.

</div>

<details>
<summary dir="rtl">کد دقیق parameterهای BLK_MEM_GEN در Layer0_DataStructure.v (خط 56 تا 118)</summary>

```verilog
  BLK_MEM_GEN_V7_3 #(
    .C_ADDRA_WIDTH(9),
    .C_ADDRB_WIDTH(9),
    .C_ALGORITHM(2),
    .C_AXI_ID_WIDTH(4),
    .C_AXI_SLAVE_TYPE(0),
    .C_AXI_TYPE(1),
    .C_BYTE_SIZE(9),
    .C_COMMON_CLK(0),
    .C_DEFAULT_DATA("0"),
    .C_DISABLE_WARN_BHV_COLL(0),
    .C_DISABLE_WARN_BHV_RANGE(0),
    .C_ENABLE_32BIT_ADDRESS(0),
    .C_FAMILY("kintex7"),
    .C_HAS_AXI_ID(0),
    .C_HAS_ENA(1),
    .C_HAS_ENB(1),
    .C_HAS_INJECTERR(0),
    .C_HAS_MEM_OUTPUT_REGS_A(0),
    .C_HAS_MEM_OUTPUT_REGS_B(0),
    .C_HAS_MUX_OUTPUT_REGS_A(0),
    .C_HAS_MUX_OUTPUT_REGS_B(0),
    .C_HAS_REGCEA(0),
    .C_HAS_REGCEB(0),
    .C_HAS_RSTA(0),
    .C_HAS_RSTB(0),
    .C_HAS_SOFTECC_INPUT_REGS_A(0),
    .C_HAS_SOFTECC_OUTPUT_REGS_B(0),
    .C_INIT_FILE("BlankString"),
    .C_INIT_FILE_NAME("Layer0_DataStructure.mif"),
    .C_INITA_VAL("0"),
    .C_INITB_VAL("0"),
    .C_INTERFACE_TYPE(0),
    .C_LOAD_INIT_FILE(1),
    .C_MEM_TYPE(4),
    .C_MUX_PIPELINE_STAGES(0),
    .C_PRIM_TYPE(1),
    .C_READ_DEPTH_A(341),
    .C_READ_DEPTH_B(341),
    .C_READ_WIDTH_A(66),
    .C_READ_WIDTH_B(66),
    .C_RST_PRIORITY_A("CE"),
    .C_RST_PRIORITY_B("CE"),
    .C_RST_TYPE("SYNC"),
    .C_RSTRAM_A(0),
    .C_RSTRAM_B(0),
    .C_SIM_COLLISION_CHECK("ALL"),
    .C_USE_BRAM_BLOCK(0),
    .C_USE_BYTE_WEA(0),
    .C_USE_BYTE_WEB(0),
    .C_USE_DEFAULT_DATA(0),
    .C_USE_ECC(0),
    .C_USE_SOFTECC(0),
    .C_WEA_WIDTH(1),
    .C_WEB_WIDTH(1),
    .C_WRITE_DEPTH_A(341),
    .C_WRITE_DEPTH_B(341),
    .C_WRITE_MODE_A("WRITE_FIRST"),
    .C_WRITE_MODE_B("WRITE_FIRST"),
    .C_WRITE_WIDTH_A(66),
    .C_WRITE_WIDTH_B(66),
    .C_XDEVICEFAMILY("kintex7")
  )
```

</details>

<div dir="rtl">

## ۷. `sim/unit/`: آزمایش کوچک آزادسازی layer

### مسئله

هر layer مشترک یک arbiter دارد (`MC_LayerArbiter`). هسته‌ای که layer را گرفته، باید آن را آزاد کند تا نوبت به
بعدی برسد. آزادسازی معمولاً با `ip_end` هر دو مسیر L و H است.

ولی اگر مسیری با **range violation** از layer بیرون برود، `ip_end` نمی‌فرستد. پس layer هیچ‌وقت آزاد نمی‌شود
و هسته‌ی بعدی برای همیشه صبر می‌کند.

راه‌حل در `MC_Top`: `Finish` هر هسته هم layer را آزاد می‌کند. در کد `MC_Top` این همیشه روشن است:

</div>

```verilog
.Release (LaneRelease_L0 | Finish_v),
```

<div dir="rtl">

و `MC_LayerArbiter` آزادسازیِ هسته‌ای را که layer را ندارد نادیده می‌گیرد.

### آزمایش

آزمایش کامل (`tb_fgema`) هیچ range violation تولید نمی‌کند. پس `tb_relfin.v` خود arbiter را مستقیم آزمایش
می‌کند، با 4 هسته:

1. هسته‌ی 0 layer را می‌گیرد.
2. هسته‌ی 1 درخواست می‌دهد و باید صبر کند (`stall[1] = 1`).
3. 5 کلاک می‌گذرد و هیچ آزادسازی نمی‌آید (مثل range violation). layer باید پیش هسته‌ی 0 بماند.
4. هسته‌ی 2 که چیزی ندارد `Finish` می‌دهد. نباید چیزی عوض شود.
5. هسته‌ی 0 `Finish` می‌دهد. layer باید به هسته‌ی 1 برسد.

parameter `RELFIN` در testbench تعیین می‌کند `Finish` به `Release` برود یا نه. `run_relfin.sh` هر دو را اجرا
می‌کند:

- `RELFIN=1`: باید `RELFIN UNIT PASS` چاپ شود.
- `RELFIN=0` (رفتار قدیمی): باید یک خط `FAIL` در قدم 5 بیاید، چون هسته‌ی 1 برای همیشه صبر می‌کند.

</div>

<details>
<summary dir="rtl">کد دقیق tb_relfin.v (خط 1 تا 30)</summary>

```verilog
`timescale 1ns/1ps
// Unit check of WORK-RELFIN-01 on MC_LayerArbiter (as Arbiter_L0..L2 are built in MC_Top):
// core 0 takes the layer and leaves it through a range violation (no lane end, so
// rel_L = 0); core 1 waits. With RELFIN=1 core 0's Finish must hand the layer to core 1.
// A Finish from a core that holds nothing must change nothing.
module tb_relfin;
  reg Clk = 0, Reset = 1; always #5 Clk = ~Clk;
  reg [3:0] req = 0, rel_l = 0, fin = 0;
  parameter RELFIN = 1;
  wire [3:0] relfin_v = (RELFIN != 0) ? fin : 4'b0;
  wire [3:0] own, stall;
  MC_LayerArbiter #(.N(4)) arb (.Clk(Clk), .Reset(Reset), .Request(req), .Release(rel_l | relfin_v),
      .Owner(own), .Stall(stall), .Busy());
  integer err = 0;
  initial begin
    repeat (3) @(posedge Clk); #1 Reset = 0;
    req = 4'b0001; @(posedge Clk); #1 req = 0; @(posedge Clk); #1;            // core 0 takes the layer
    if (own !== 4'b0001) begin err=err+1; $display("FAIL own=%b (want 0001)", own); end
    req = 4'b0010; @(posedge Clk); #1 req = 0; @(posedge Clk); #1;            // core 1 asks, must wait
    if (own !== 4'b0001 || stall[1] !== 1'b1) begin err=err+1; $display("FAIL core1 not stalled own=%b stall=%b", own, stall); end
    repeat (5) @(posedge Clk); #1;                      // range violation: no lane end
    if (own !== 4'b0001) begin err=err+1; $display("FAIL layer moved without release own=%b", own); end
    fin = 4'b0100; @(posedge Clk); #1 fin = 0; @(posedge Clk); #1;            // core 2 finishes, holds nothing
    if (own !== 4'b0001 || stall[1] !== 1'b1) begin err=err+1; $display("FAIL foreign Finish changed state own=%b", own); end
    fin = 4'b0001; @(posedge Clk); #1 fin = 0; @(posedge Clk); #1;            // core 0 finishes its read
    if (own !== 4'b0010 || stall[1] !== 1'b0) begin err=err+1; $display("FAIL hand-over own=%b stall=%b (want own 0010)", own, stall); end
    if (err == 0) $display("RELFIN UNIT PASS (RELFIN=%0d)", RELFIN); else $display("RELFIN UNIT FAIL %0d", err);
    $finish;
  end
endmodule
```

</details>

<div dir="rtl">

</div>

<details>
<summary dir="rtl">کد دقیق run_relfin.sh (خط 1 تا 28)</summary>

```bash
#!/usr/bin/env bash
# run_relfin.sh -- unit check of the layer-release fix (RELFIN, MC_Top) on MC_LayerArbiter.
#
#   ./sim/unit/run_relfin.sh
#
# A core that leaves a layer through a range violation sends no ip_end, so the layer
# arbiter never sees a release from that pass. With RELFIN=1 MC_Top also releases on the
# core's Finish. The system test never produces a range violation, so this bench drives
# the arbiter directly: core 0 takes the layer and never releases it, core 1 waits, then
# core 2 (holding nothing) and core 0 finish. Expected:
#   RELFIN=1 -> "RELFIN UNIT PASS"              (the layer goes to core 1)
#   RELFIN=0 -> one FAIL line on the hand-over  (the old behaviour: core 1 waits forever)
# Needs ISE 14.7 at /opt/Xilinx/14.7/ISE_DS (edit ISE= below otherwise).
set -euo pipefail
ISE=/opt/Xilinx/14.7/ISE_DS/settings64.sh
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
. "$ROOT/sim/gcc14.sh"     # GCC >= 14: see that file
RUN=$ROOT/run_unit_relfin
rm -rf "$RUN" && mkdir -p "$RUN" && cd "$RUN"
printf 'verilog work "%s"\nverilog work "%s"\nverilog work "%s"\n' \
    "$ROOT/rtl/MC_Queue.v" "$ROOT/rtl/MC_LayerArbiter.v" "$ROOT/sim/unit/tb_relfin.v" > relfin.prj
printf 'run all\nquit\n' > run.tcl
for v in 1 0; do
    echo "== RELFIN=$v"
    bash -c "source $ISE >/dev/null && \
      fuse -intstyle ise -prj relfin.prj -generic_top RELFIN=$v -o relfin$v.exe work.tb_relfin > fuse$v.log 2>&1 && \
      ./relfin$v.exe -tclbatch run.tcl" | grep -E "RELFIN UNIT|FAIL"
done
```

</details>

<div dir="rtl">

## ۸. خلاصه

1. `tb_fgema.v` همان testbench GEMA است، با `MC_Top` به‌جای `LISA` و 26 تغییر علامت‌خورده.
2. مدل DRAM عوض نشده است: همان مدل GEMA با `tCAS = 11`.
3. testbench با رسیدن 500 جواب «ALL PASS» می‌گوید؛ درستیِ جواب‌ها را `check_results.py` با جواب GEMA
   می‌سنجد.
4. با `NC = 4`: 49,556 کلاک، و 500 از 500 جواب برابر GEMA.
5. `sim/unit/` یک مورد خاص (آزادسازی layer با `Finish`) را جدا آزمایش می‌کند.

</div>
