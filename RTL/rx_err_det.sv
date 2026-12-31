module rx_err_det(
    input  logic [10 : 0]  di,
    input  logic [3 : 0]   pi,
    output logic           err
);
    logic [3 : 0] s;

    assign s[3] = ((di[0] ^ di[1]) ^ (di[2] ^ di[4])) ^ ((di[7] ^ di[10]) ^ (di[6] ^ pi[3]));
    assign s[2] = ((di[3] ^ di[4]) ^ (di[2] ^ di[5])) ^ ((di[7] ^ di[10]) ^ (di[9] ^ pi[2]));
    assign s[1] = ((di[3] ^ di[4]) ^ (di[1] ^ di[2])) ^ ((di[6] ^ di[8])  ^ (di[9] ^ pi[1]));
    assign s[0] = ((di[0] ^ di[1]) ^ (di[2] ^ di[3])) ^ ((di[5] ^ di[7])  ^ (di[8] ^ pi[0]));

    assign err = |s;
endmodule
