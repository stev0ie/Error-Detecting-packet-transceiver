module rx_err_det(
    input  logic [10 : 0]  di,
    input  logic [3 : 0]   pi,
    output logic           err
);

    logic [3 : 0] pl;

    logic [3 : 0] s;

    assign pl [3] = di[0] ^ di[1] ^ di[2] ^ di[4] ^ di[6] ^ di[7] ^ di[10];
    assign pl [2] = di[2] ^ di[3] ^ di[4] ^ di[5] ^ di[7] ^ di[9] ^ di[10];
    assign pl [1] = di[1] ^ di[2] ^ di[3] ^ di[4] ^ di[6] ^ di[8] ^ di[9];
    assign pl [0] = di[0] ^ di[1] ^ di[2] ^ di[3] ^ di[5] ^ di[7] ^ di[8];
    
    assign s = pl ^ pi;

    assign err = |s;
endmodule