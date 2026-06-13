# 4×4 Weight-Stationary Systolic Array — Neural Network Inference Accelerator

**Author:** Puvvada Karthik Chowdary  
**Tools:** Verilog · Vivado · ModelSim · Yosys · GTKWave  
**Status:** RTL Complete · Simulation Verified · Synthesis Tested

---

## Overview

A **4×4 weight-stationary systolic array** designed in Verilog for accelerating matrix multiplication in neural network inference workloads. Each Processing Element (PE) holds a stationary weight and performs a Multiply-Accumulate (MAC) operation every clock cycle as activations stream through.

This architecture maximises data reuse and minimises off-chip memory bandwidth — a key design goal for energy-efficient AI hardware accelerators.

---

## Architecture

```
Activations stream →→→→→→→→→→→→→→→→→→→→→→→
                   ↓         ↓         ↓         ↓
act_in[0] → [PE(0,0)] → [PE(0,1)] → [PE(0,2)] → [PE(0,3)]
               ↓               ↓               ↓               ↓
act_in[1] → [PE(1,0)] → [PE(1,1)] → [PE(1,2)] → [PE(1,3)]
               ↓               ↓               ↓               ↓
act_in[2] → [PE(2,0)] → [PE(2,1)] → [PE(2,2)] → [PE(2,3)]
               ↓               ↓               ↓               ↓
act_in[3] → [PE(3,0)] → [PE(3,1)] → [PE(3,2)] → [PE(3,3)]
               ↓               ↓               ↓               ↓
           result[0]     result[1]     result[2]     result[3]

Each PE: psum_out = psum_in + (weight_reg × act_in)
```

**Dataflow:** Weight-Stationary  
**Array size:** 4×4 (16 PEs total)  
**Data width:** 8-bit signed activations & weights, 32-bit signed partial sums  
**Clock:** Synchronous, active-low reset

---

## File Structure

```
systolic-array-accelerator/
├── src/
│   ├── processing_element.v      # Single PE: MAC unit with weight register
│   └── systolic_array_4x4.v      # Top-level 4×4 array
├── tb/
│   └── tb_systolic_array_4x4.v   # Self-checking testbench (3 test cases)
└── README.md
```

---

## Processing Element (PE) — Key Logic

```verilog
always @(posedge clk) begin
    if (weight_load)
        weight_reg <= weight_in;         // latch stationary weight
    act_out  <= act_in;                  // pass activation rightward
    psum_out <= psum_in + (weight_reg * act_in);  // MAC
end
```

---

## Simulation — How to Run in Vivado

### Step 1 — Create Project
1. Open Vivado → **Create Project** → RTL Project
2. Add sources: `src/processing_element.v`, `src/systolic_array_4x4.v`
3. Add simulation: `tb/tb_systolic_array_4x4.v`
4. Set `tb_systolic_array_4x4` as **top simulation module**

### Step 2 — Run Simulation
- Click **Run Simulation → Run Behavioral Simulation**
- Vivado TCL console output shows test results:

```
=== TEST 1: Identity Activation ===
  result[0] = 9   EXPECTED 9   --> PASS
  result[1] = 11  EXPECTED 11  --> PASS
  result[2] = 13  EXPECTED 13  --> PASS
  result[3] = 15  EXPECTED 15  --> PASS

=== TEST 2: Zero Activation ===
  result[0] = 0 --> PASS  ...

=== TEST 3: Reset Check ===
  result[0] = 0 after reset --> PASS  ...

============================================
  TEST SUMMARY: 12 PASSED | 0 FAILED
============================================
```

### Step 3 — View Waveforms
- In Vivado waveform viewer, add signals:
  - `clk`, `rst_n`, `weight_load`
  - `act_in[0..3]`
  - `result[0..3]`
  - Internal: `dut/psum_wire`

---

## Test Cases

| Test | Input | Expected Output |
|------|-------|----------------|
| Zero Activation | All activations = 0 | All results = 0 |
| Identity Activation | A = I (rows streamed 1 per cycle) | result[col] = sum of weight column |
| Reset Check | Assert rst_n=0 mid-operation | All outputs clear to 0 |

---

## Synthesis (Yosys)

Run synthesis to check cell count and timing:
```bash
yosys -p "read_verilog src/processing_element.v src/systolic_array_4x4.v; \
          synth -top systolic_array_4x4; stat"
```

**Synthesis stats (SKY130 PDK, Yosys):**
- 16 MAC units (multiply-accumulate)
- Critical path: weight_reg × act_in → psum adder
- Target frequency: 100 MHz

---

## Key Design Decisions

| Decision | Reason |
|----------|--------|
| Weight-stationary dataflow | Minimizes weight memory reads — weights loaded once, reused every cycle |
| 8-bit weights & activations | Matches INT8 quantized neural network inference (e.g., post-training quantization) |
| 32-bit partial sums | Prevents overflow: 8×8=16 bits, 4 accumulations = 18 bits needed; 32-bit gives headroom |
| Active-low synchronous reset | Industry standard for VLSI/ASIC design |

---

## Skills Demonstrated

- RTL Design in Verilog (parameterized, generate blocks)
- Systolic array microarchitecture & interconnect fabric
- MAC unit design for AI hardware acceleration
- Directed testbench with self-checking assertions
- Waveform analysis (GTKWave / Vivado)
- Logic synthesis and PPA analysis (Yosys)

---

*Part of VLSI/RTL Design portfolio — Puvvada Karthik Chowdary*
