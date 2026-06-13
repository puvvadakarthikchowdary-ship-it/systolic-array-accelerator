// ============================================================
// Module  : systolic_array_4x4
// Project : 4x4 Weight-Stationary Systolic Array
// Author  : Puvvada Karthik Chowdary
// Desc    : 4x4 grid of PEs. Weights stationary inside PEs.
//           Activations stream left→right row by row.
//           Partial sums accumulate top→bottom per column.
//           Output sums available at bottom row after pipeline fill.
//
//   Layout (row, col):
//      (0,0)(0,1)(0,2)(0,3)
//      (1,0)(1,1)(1,2)(1,3)
//      (2,0)(2,1)(2,2)(2,3)
//      (3,0)(3,1)(3,2)(3,3)
//
//   act_in[r]    → feeds row r from the left
//   psum_in[c]   → feeds col c from the top (tied to 0 from outside)
//   result[c]    → output partial sum at bottom of col c
// ============================================================

module systolic_array_4x4 (
    input  wire        clk,
    input  wire        rst_n,

    // Weight load control
    input  wire        weight_load,               // broadcast: load all weights
    input  wire signed [7:0] weight_in [0:3][0:3], // weight_in[row][col]

    // Activation inputs — one per row, streamed in
    input  wire signed [7:0] act_in [0:3],        // act_in[row]

    // Top partial-sum injection (normally 0)
    input  wire signed [31:0] psum_in [0:3],      // psum_in[col]

    // Results — bottom of each column
    output wire signed [31:0] result [0:3]         // result[col]
);

    // ---- Internal activation wires: act_wire[row][col] --------
    // act_wire[r][0]  = act_in[r]  (leftmost input)
    // act_wire[r][c+1]= act_out of PE(r,c)
    wire signed [7:0]  act_wire [0:3][0:4];

    // ---- Internal psum wires: psum_wire[row][col] -------------
    // psum_wire[0][c] = psum_in[c]  (top injection)
    // psum_wire[r+1][c] = psum_out of PE(r,c)
    wire signed [31:0] psum_wire [0:4][0:3];

    // Connect boundary activations
    genvar r, c;
    generate
        for (r = 0; r < 4; r = r + 1) begin : act_boundary
            assign act_wire[r][0] = act_in[r];
        end
    endgenerate

    // Connect boundary psums (top row injection)
    generate
        for (c = 0; c < 4; c = c + 1) begin : psum_boundary
            assign psum_wire[0][c] = psum_in[c];
        end
    endgenerate

    // Instantiate 4x4 PE grid
    generate
        for (r = 0; r < 4; r = r + 1) begin : row_gen
            for (c = 0; c < 4; c = c + 1) begin : col_gen
                processing_element pe_inst (
                    .clk         (clk),
                    .rst_n       (rst_n),
                    .weight_load (weight_load),
                    .weight_in   (weight_in[r][c]),
                    .act_in      (act_wire[r][c]),
                    .psum_in     (psum_wire[r][c]),
                    .act_out     (act_wire[r][c+1]),
                    .psum_out    (psum_wire[r+1][c])
                );
            end
        end
    endgenerate

    // Bottom row outputs are the final results
    generate
        for (c = 0; c < 4; c = c + 1) begin : result_assign
            assign result[c] = psum_wire[4][c];
        end
    endgenerate

endmodule
