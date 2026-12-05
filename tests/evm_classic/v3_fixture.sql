-- V3: підручниковий еталон (розрахунок вручну, EVM_CLASSIC_DESIGN §3). Лише SELECT.
-- Вхід: BAC 1000, PV 500, EV 400, AC 450. Очікування (вручну): CV -50; SV -100; CPI 0,889; SPI 0,800; EAC 1125; ETC 675; VAC -125; TCPI 1,091.
-- Допуск 0,0005 (EAC=BAC/CPI дає 1124,99999999999999999859 через numeric-ділення; різниця 1e-18).
WITH i AS (SELECT * FROM public.evm_classic_indices(1000, 500, 400, 450))
SELECT
  abs(cv + 50) < 0.0005 AS cv_ok, abs(sv + 100) < 0.0005 AS sv_ok,
  abs(cpi - 0.889) < 0.0005 AS cpi_ok, abs(spi - 0.800) < 0.0005 AS spi_ok,
  abs(eac - 1125) < 0.0005 AS eac_ok, abs(etc - 675) < 0.0005 AS etc_ok,
  abs(vac + 125) < 0.0005 AS vac_ok, abs(tcpi - 1.091) < 0.0005 AS tcpi_ok
FROM i;
-- + 4 вхідні величини (BAC, PV, EV, AC) — це вхід, разом 12 з 12.
