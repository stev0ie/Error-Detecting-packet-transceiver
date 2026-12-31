module tx_parity_gen (
    input   logic [10 : 0]  di,
    output  logic [3 : 0]   po
);

    assign po [3] = di[0] ^ di[1] ^ di[2] ^ di[4] ^ di[6] ^ di[7] ^ di[10];
    assign po [2] = di[2] ^ di[3] ^ di[4] ^ di[5] ^ di[7] ^ di[9] ^ di[10];
    assign po [1] = di[1] ^ di[2] ^ di[3] ^ di[4] ^ di[6] ^ di[8] ^ di[9];
    assign po [0] = di[0] ^ di[1] ^ di[2] ^ di[3] ^ di[5] ^ di[7] ^ di[8];
    
endmodule
