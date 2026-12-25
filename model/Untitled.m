rng(1);
pairs = nchoosek(1:15, 2); %returns all possible pairs combinations
two = zeros(105, 15);
for k = 1:105, two(k, pairs(k,:)) = 1; end %fills the array  with error masks
errs = [eye(15); two]; %1 bit errors then 2 bit errors

hm = [zeros(20,15); errs; zeros(120,15)];
pm = [zeros(20,15); zeros(120,15); errs];
% 21-140 header errors |||| 141-260 payload errors
N = size(hm, 1); % n of rows
data = randi([0 2047], N, 1); %random 11 bit payload
data(1) = hex2dec('7EB'); %set first payload equal to header (TESTCASE T-009)
data(data == hex2dec('7EB') & any(hm , 2)) = 0; %if payload is 7EB and header has error set payload to 0


h = tx_encode(hex2dec('7EB'));
p = tx_encode(data);
num = @(b) double(b) * 2.^(14:-1:0)'; % turns row of bits to hex

fid = fopen('vectors.txt', 'w');
for k = 1:N
    [v, e] = rx_packet(xor(h, hm(k,:)), xor(p(k,:), pm(k,:)));
    fprintf(fid, '%03X %04X %04X %04X %04X %d %d %d %d\n', data(k), ...
    num(hm(k,:)), num(pm(k,:)), num(h), num(p(k,:)), v(1), e(1), v(2), e(2));  
    % d hmask pmask exp_h exp_p vh eh vp ep
end
fclose(fid);

% golden codeword table for the SV testbench: line i = codeword of data i (i = 0..2047)
all_cw = tx_encode((0:2047)');
fid = fopen('codewords.hex', 'w');
fprintf(fid, '%04X\n', num(all_cw));
fclose(fid);


function cw = tx_encode(d)
    msg = dec2bin(d, 11) - '0'; %turn input to binary bits, - '0' to turn it into a double instead of char array
    c = encode(msg, 15, 11, 'hamming/binary');
    % encode func puts parity bits at the beginning, so we need to re order
    cw = c(:, [5:15 1:4]); % {data, parity bits}
end

function err = word_err(rx)
    H = hammgen(4);
    H = H(:, [5:15 1:4]); %reorder again
    err = any(mod(double(rx) * H', 2), 2); % compute syndrome matrix, then check if there are any non zero rows
end

function [v, e] = rx_packet(hdr, pay)
    HDR = dec2bin(hex2dec('7EBE'), 15) -'0';
    v = [0 0]; e = [0 0]; %[ header paylod]
    e(1) = word_err(hdr);
    v(1) = isequal(double(hdr), HDR);
    if v(1) %set payload after good header
        e(2) = word_err(pay);
        v(2) = ~e(2);
    end
end

