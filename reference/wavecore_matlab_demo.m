% Floating-point model-only synthetic OFDM phase correction demonstration.
% No Communications Toolbox dependency; not a standards-compliant air link.
rng(27);N=64;cp=16;frames=200;snrs=0:5:30;ber=zeros(size(snrs));
for s=1:numel(snrs)
 errors=0; bits_total=0;
 for f=1:frames
  bits=randi([0 1],N-2,2);
  freq=[0;1024;768*(1-2*bits(:,1))+1j*768*(1-2*bits(:,2))];
  time=ifft(freq)*N;
  tx=[time(end-cp+1:end);time]*exp(1j*(2*pi*rand-pi));
  sigma=sqrt(mean(abs(time).^2)/(2*10^(snrs(s)/10)));
  rx=tx+sigma*(randn(size(tx))+1j*randn(size(tx)));
  y=fft(rx(cp+1:end))/N;
  corr=y(3:end)*conj(y(2))/1024;
  decoded=[real(corr)<0,imag(corr)<0];
  errors=errors+nnz(bits~=decoded);bits_total=bits_total+numel(bits);
 end
 ber(s)=errors/bits_total;
end
disp(table(snrs',ber','VariableNames',{'SNR_dB','BER'}));
semilogy(snrs,max(ber,1/bits_total),'o-');grid on;
xlabel('Time-domain SNR (dB)');ylabel('BER (zero at one-error plotting floor)');
title('WaveCore MATLAB floating-point QPSK OFDM');
