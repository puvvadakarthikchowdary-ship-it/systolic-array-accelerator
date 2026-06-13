// ============================================================
// Module  : processing_element
// Project : 4x4 Weight-Stationary Systolic Array
// Author  : Puvvada Karthik Chowdary
// Desc    : Single PE — holds one weight, multiplies with
//           activation passing through, accumulates partial sum.
//           Data flows: activation left→right, psum top→bottom.
// ============================================================

module processing_element (
    input  wire        clk,
    input  wire        rst_n,       // active-low sync reset
    input  wire        weight_load, // 1 = latch weight_in this cycle
    input  wire signed [7:0]  weight_in,   // weight to load
    input  wire signed [7:0]  act_in,      // activation from left
    input  wire signed [31:0] psum_in,     // partial sum from above
    output reg  signed [7:0]  act_out,     // activation passed right
    output reg  signed [31:0] psum_out     // accumulated psum downward
);

    reg signed [7:0] weight_reg;

    always @(posedge clk) begin
        if (!rst_n) begin
            weight_reg <= 8'sd0;
            act_out    <= 8'sd0;
            psum_out   <= 32'sd0;
        end else begin
            // Load weight when told
            if (weight_load)
                weight_reg <= weight_in;

            // Pass activation rightward (1-cycle pipeline register)
            act_out <= act_in;

            // MAC: accumulate weight * activation into psum
            psum_out <= psum_in + (weight_reg * act_in);
        end
    end

endmodule
