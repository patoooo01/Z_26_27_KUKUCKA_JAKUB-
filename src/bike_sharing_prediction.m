%% 1. Načítanie a predspracovanie dát
clear; clc; close all;

% Automatické načítanie súboru ../data/hour.csv vzhľadom na polohu skriptu
scriptDir = fileparts(mfilename('fullpath'));
defaultDataPath = fullfile(scriptDir, '..', 'data', 'hour.csv');

if isfile(defaultDataPath)
    data = readtable(defaultDataPath);
elseif isfile('hour.csv')
    data = readtable('hour.csv');
else
    [file, path] = uigetfile('*.csv', 'Vyberte súbor hour.csv');
    if isequal(file, 0), error('Nebolo vybrané žiadne CSV.'); end
    data = readtable(fullfile(path, file));
end

% Uloženie dátumu pre výpis a kontrolu chronologického rozdelenia
dates = data.dteday;

% Kontrola kvality dát a anomálií
fprintf('--- Kontrola kvality dát (hour.csv) ---\n');
fprintf('Počet záznamov: %d | Počet hodín s hum = 0: %d | windspeed = 0: %d | weathersit = 4: %d\n', ...
    height(data), sum(data.hum == 0), sum(data.windspeed == 0), sum(data.weathersit == 4));
fprintf('Korelácia temp vs. atemp: %.4f\n\n', corr(data.temp, data.atemp));

% Odstránenie atribútov spôsobujúcich únik dát (data leakage) a ID
data.instant = [];
data.dteday = [];
data.casual = [];
data.registered = [];

% Konverzia kategoriálnych premenných na typ 'categorical'
catCols = {'season', 'yr', 'mnth', 'hr', 'holiday', 'weekday', 'workingday', 'weathersit'};
for i = 1:numel(catCols)
    data.(catCols{i}) = categorical(data.(catCols{i}));
end

predictors = {'hr', 'weekday', 'season', 'mnth', 'holiday', 'workingday', ...
              'yr', 'weathersit', 'temp', 'atemp', 'hum', 'windspeed'};
target = 'cnt';

%% 2. Chronologické rozdelenie dát (80 % trénovacia, 20 % testovacia množina)
nTotal = height(data);
splitIdx = floor(0.8 * nTotal);

trainData = data(1:splitIdx, :);
testData  = data(splitIdx+1:end, :);

XTrain = trainData(:, predictors);
yTrain = trainData.(target);

XTest  = testData(:, predictors);
yTest  = testData.(target);

fprintf('--- Rozsah chronologického rozdelenia ---\n');
fprintf('Trénovacia množina (1:%d):     %s až %s | priemer = %.2f | max = %d\n', ...
    splitIdx, string(dates(1)), string(dates(splitIdx)), mean(yTrain), max(yTrain));
fprintf('Testovacia množina (%d:%d): %s až %s | priemer = %.2f | max = %d\n\n', ...
    splitIdx+1, nTotal, string(dates(splitIdx+1)), string(dates(nTotal)), mean(yTest), max(yTest));

%% 3. Trénovanie základných regresných modelov
% Pozn.: Bez 'NumVariablesToSample' ide o Bagged Decision Trees.
% Pre striktný Random Forest pridajte: 'NumVariablesToSample', floor(numel(predictors)/3)
tRF = templateTree('Reproducible', true, 'MinLeafSize', 5);
mdlRF = fitrensemble(XTrain, yTrain, ...
    'Method', 'Bag', ...
    'NumLearningCycles', 100, ...
    'Learners', tRF);

tGB = templateTree('Reproducible', true, 'MaxNumSplits', 15);
mdlGB = fitrensemble(XTrain, yTrain, ...
    'Method', 'LSBoost', ...
    'NumLearningCycles', 150, ...
    'LearnRate', 0.1, ...
    'Learners', tGB);

yPredRF = max(0, predict(mdlRF, XTest));
yPredGB = max(0, predict(mdlGB, XTest));

maeRF  = mean(abs(yTest - yPredRF));
rmseRF = sqrt(mean((yTest - yPredRF).^2));

maeGB  = mean(abs(yTest - yPredGB));
rmseGB = sqrt(mean((yTest - yPredGB).^2));

fprintf('--- Základné modely (všetkých 12 prediktorov) ---\n');
fprintf('Random Forest:     MAE = %.2f | RMSE = %.2f\n', maeRF, rmseRF);
fprintf('Gradient Boosting: MAE = %.2f | RMSE = %.2f\n\n', maeGB, rmseGB);

%% 4. Experimentálny vplyv premennej 'yr' a kolinearity 'temp'/'atemp'
predNoYr = setdiff(predictors, {'yr'}, 'stable');
mdlGB_noYr = fitrensemble(XTrain(:, predNoYr), yTrain, ...
    'Method', 'LSBoost', 'NumLearningCycles', 150, 'LearnRate', 0.1, 'Learners', tGB);
yPredGB_noYr = max(0, predict(mdlGB_noYr, XTest(:, predNoYr)));
mae_noYr  = mean(abs(yTest - yPredGB_noYr));
rmse_noYr = sqrt(mean((yTest - yPredGB_noYr).^2));

predNoAtemp = setdiff(predictors, {'atemp'}, 'stable');
mdlGB_noAtemp = fitrensemble(XTrain(:, predNoAtemp), yTrain, ...
    'Method', 'LSBoost', 'NumLearningCycles', 150, 'LearnRate', 0.1, 'Learners', tGB);
yPredGB_noAtemp = max(0, predict(mdlGB_noAtemp, XTest(:, predNoAtemp)));
mae_noAtemp  = mean(abs(yTest - yPredGB_noAtemp));
rmse_noAtemp = sqrt(mean((yTest - yPredGB_noAtemp).^2));

fprintf('--- Porovnanie výberu vstupných atribútov (Gradient Boosting) ---\n');
fprintf('1. Plný model (12 atribútov):    MAE = %.2f | RMSE = %.2f\n', maeGB, rmseGB);
fprintf('2. Bez premennej yr (11 atrib.):  MAE = %.2f | RMSE = %.2f\n', mae_noYr, rmse_noYr);
fprintf('3. Bez premennej atemp (11 atr.): MAE = %.2f | RMSE = %.2f\n\n', mae_noAtemp, rmse_noAtemp);

%% 5. Grafické vyhodnotenie predikcie (Figure 1)
figure('Name', 'Vyhodnotenie predikcie dopytu', 'Position', [100, 100, 1100, 700]);
subplot(2, 1, 1);
nShow = 168;
plot(1:nShow, yTest(1:nShow), 'k-', 'LineWidth', 1.4); hold on;
plot(1:nShow, yPredRF(1:nShow), 'b--', 'LineWidth', 1.2);
plot(1:nShow, yPredGB(1:nShow), 'r:', 'LineWidth', 1.2);
grid on;
title('Porovnanie skutočného a predikovaného dopytu (detail prvých 7 dní testovacej množiny)');
xlabel('Čas [hodiny od začiatku testovacieho obdobia]');
ylabel('Počet vypožičaných bicyklov (cnt)');
legend('Skutočný dopyt', sprintf('Random Forest (RMSE = %.1f)', rmseRF), ...
       sprintf('Gradient Boosting (RMSE = %.1f)', rmseGB), 'Location', 'northwest');

subplot(2, 1, 2);
scatter(yTest, yPredGB, 12, 'r', 'filled', 'MarkerFaceAlpha', 0.35); hold on;
maxVal = max([yTest; yPredGB]);
plot([0, maxVal], [0, maxVal], 'k--', 'LineWidth', 1.5);
grid on;
title('Korelácia skutočného a predikovaného dopytu (Gradient Boosting – celá testovacia množina)');
xlabel('Skutočný počet bicyklov (y_{test})');
ylabel('Predikovaný počet bicyklov (y_{pred})');
legend('Predikcie modelu (GB)', 'Ideálna zhoda (y = x)', 'Location', 'northwest');

%% 6. Základná analýza dôležitosti atribútov a PDP pre 'hr' (Figure 2)
figure('Name', 'Vplyv vstupných atribútov', 'Position', [150, 150, 1100, 500]);
subplot(1, 2, 1);
impRF = predictorImportance(mdlRF);
[impSorted, sortIdx] = sort(impRF, 'ascend');
sortedNames = mdlRF.PredictorNames(sortIdx);
barh(impSorted, 'FaceColor', [0.2, 0.5, 0.8]);
set(gca, 'YTick', 1:numel(sortedNames), 'YTickLabel', sortedNames);
grid on;
title('Dôležitosť vstupných atribútov (Random Forest)');
xlabel('Relatívna dôležitosť (zníženie MSE)');

subplot(1, 2, 2);
plotPartialDependence(mdlRF, 'hr');
grid on;
title('Vplyv dennej hodiny (hr) na predikovaný dopyt');
xlabel('Hodina dňa (0 – 23)');
ylabel('Priemerný predikovaný dopyt (cnt)');

%% 7. Rozšírená analýza vplyvu atribútov (Figure 3)
figure('Name', 'Rozšírená analýza vplyvu atribútov', 'Position', [200, 100, 1200, 750]);

subplot(2, 2, 1);
impGB = predictorImportance(mdlGB);
[impGBSorted, sortIdxGB] = sort(impGB, 'ascend');
barh(impGBSorted, 'FaceColor', [0.85, 0.33, 0.1]);
set(gca, 'YTick', 1:numel(sortIdxGB), 'YTickLabel', mdlGB.PredictorNames(sortIdxGB));
grid on;
title('Dôležitosť vstupných atribútov (Gradient Boosting)');
xlabel('Relatívna dôležitosť (zníženie MSE)');

subplot(2, 2, 2);
plotPartialDependence(mdlGB, 'atemp');
grid on;
title('Parciálna závislosť: Pocitová teplota (atemp)');
xlabel('Normalizovaná pocitová teplota (0 – 1)');
ylabel('Priemerný predikovaný dopyt (cnt)');

subplot(2, 2, 3);
plotPartialDependence(mdlGB, 'weathersit');
grid on;
title('Parciálna závislosť: Poveternostné podmienky (weathersit)');
xlabel('Kategória počasia (1 = jasno, 2 = oblačno, 3 = dážď/sneh, 4 = extrém)');
ylabel('Priemerný predikovaný dopyt (cnt)');

subplot(2, 2, 4);
hours = categories(XTest.hr);
meanWork = zeros(24, 1);
meanFree = zeros(24, 1);
for h = 1:24
    idxWork = (XTest.hr == hours{h}) & (XTest.workingday == categorical(1));
    idxFree = (XTest.hr == hours{h}) & (XTest.workingday == categorical(0));
    meanWork(h) = mean(yPredGB(idxWork));
    meanFree(h) = mean(yPredGB(idxFree));
end
plot(0:23, meanWork, 'b-o', 'LineWidth', 1.5); hold on;
plot(0:23, meanFree, 'r--s', 'LineWidth', 1.5);
grid on;
title('Interakcia dennej doby a typu dňa (hr × workingday)');
xlabel('Hodina dňa (0 – 23)');
ylabel('Priemerný predikovaný dopyt (cnt)');
legend('Pracovný deň (workingday = 1)', 'Víkend / sviatok (workingday = 0)', 'Location', 'northwest');

%% 8. Chronologické rozdelenie celého datasetu (Figure 4)
figure('Name', 'Chronologické rozdelenie datasetu', 'Position', [100, 120, 1100, 420]);
plot(1:splitIdx, yTrain, 'Color', [0.2, 0.5, 0.8]); hold on;
plot(splitIdx+1:nTotal, yTest, 'Color', [0.85, 0.33, 0.1]);
xline(splitIdx, 'k--', 'LineWidth', 1.8);
grid on;
title('Chronologické rozdelenie dát: Trénovacia (80 %) vs. Testovacia množina (20 %)');
xlabel('Poradový index hodinového záznamu');
ylabel('Počet vypožičaných bicyklov (cnt)');
legend('Trénovacia množina (80 %)', 'Testovacia množina (20 %)', ...
       'Hranica rozdelenia (splitIdx)', 'Location', 'northwest');

%% 9. Heatmapa hr × weekday (Figure 5) a PDP pre sezónu (Figure 6)
figure('Name', 'Heatmapa dopytu', 'Position', [120, 140, 1000, 450]);
tblHeat = groupsummary(data, {'weekday', 'hr'}, 'mean', 'cnt');
h = heatmap(tblHeat, 'hr', 'weekday', 'ColorVariable', 'mean_cnt');
h.Title = 'Priemerný dopyt podľa dňa v týždni a hodiny (celý dataset)';
h.XLabel = 'Hodina dňa (0 – 23)';
h.YLabel = 'Deň v týždni (0 = Ne, 1 = Po, ..., 6 = So)';
h.Colormap = parula;

figure('Name', 'Parciálna závislosť - sezóna', 'Position', [160, 160, 750, 450]);
plotPartialDependence(mdlGB, 'season');
grid on;
title('Parciálna závislosť: Ročné obdobie (season)');
xlabel('Sezóna (1 = zima, 2 = jar, 3 = leto, 4 = jeseň)');
ylabel('Priemerný predikovaný dopyt (cnt)');

%% 10. Analýza rezíduí podľa hodiny dňa (Figure 7)
figure('Name', 'Analýza rezíduí podľa hodiny dňa', 'Position', [180, 180, 1100, 430]);
residualsGB = yTest - yPredGB;
boxplot(residualsGB, XTest.hr);
yline(0, 'r--', 'LineWidth', 1.2);
grid on;
title('Rozdelenie chýb predikcie (rezíduí) Gradient Boosting podľa dennej hodiny');
xlabel('Hodina dňa (0 – 23)');
ylabel('Chyba predikcie (y_{test} - y_{pred})');

%% 11. Konvergencia testovacej chyby RMSE vs. počet stromov (Figure 8)
figure('Name', 'Konvergencia chyby modelov', 'Position', [220, 200, 950, 440]);
rmseCurveRF = sqrt(loss(mdlRF, XTest, yTest, 'Mode', 'cumulative'));
rmseCurveGB = sqrt(loss(mdlGB, XTest, yTest, 'Mode', 'cumulative'));

plot(1:numel(rmseCurveRF), rmseCurveRF, 'b-', 'LineWidth', 1.6); hold on;
plot(1:numel(rmseCurveGB), rmseCurveGB, 'r-', 'LineWidth', 1.6);
grid on;
title('Vývoj testovacej chyby RMSE v závislosti od počtu stromov v ansámbli');
xlabel('Počet stromov (NumLearningCycles)');
ylabel('Testovacie RMSE [bicyklov/h]');
legend('Random Forest (Bagging)', 'Gradient Boosting (LSBoost)', 'Location', 'northeast');

%% 12. Demonštrácia na nepoznaných dátach
testDates = dates(splitIdx+1:end);
idxDemo = [1, 50, 200, 500, 1000, 1500, 2000, 2500];
idxDemo = idxDemo(idxDemo <= height(XTest));

demoTbl = table( ...
    string(testDates(idxDemo)), XTest.hr(idxDemo), XTest.weekday(idxDemo), ...
    XTest.season(idxDemo), XTest.weathersit(idxDemo), XTest.temp(idxDemo), ...
    yTest(idxDemo), round(yPredRF(idxDemo), 1), round(yPredGB(idxDemo), 1), ...
    round(yTest(idxDemo) - yPredGB(idxDemo), 1), ...
    'VariableNames', {'Datum', 'hr', 'weekday', 'season', 'weathersit', 'temp', ...
                      'Skutocny_cnt', 'Pred_RF', 'Pred_GB', 'Chyba_GB'});

disp('--- Demonštrácia 1: Predikcie na vybraných vzorkách z XTest ---');
disp(demoTbl);

% Pozn.: season: 1 = zima, 2 = jar, 3 = leto, 4 = jeseň (podľa hour.csv)
newInputs = table( ...
    categorical({'8'; '14'; '22'}, categories(XTrain.hr)), ...
    categorical({'1'; '6'; '3'}, categories(XTrain.weekday)), ...
    categorical({'2'; '2'; '4'}, categories(XTrain.season)), ...
    categorical({'6'; '6'; '12'}, categories(XTrain.mnth)), ...
    categorical({'0'; '0'; '0'}, categories(XTrain.holiday)), ...
    categorical({'1'; '0'; '1'}, categories(XTrain.workingday)), ...
    categorical({'1'; '1'; '1'}, categories(XTrain.yr)), ...
    categorical({'1'; '1'; '3'}, categories(XTrain.weathersit)), ...
    [0.65; 0.72; 0.25], ...
    [0.63; 0.68; 0.25], ...
    [0.50; 0.45; 0.85], ...
    [0.15; 0.12; 0.35], ...
    'VariableNames', predictors);

predNewRF = round(max(0, predict(mdlRF, newInputs)), 1);
predNewGB = round(max(0, predict(mdlGB, newInputs)), 1);

newInputs.Pred_RF = predNewRF;
newInputs.Pred_GB = predNewGB;

disp('--- Demonštrácia 2: Predikcie pre vlastné zadané podmienky ---');
disp(newInputs(:, {'hr', 'weekday', 'season', 'weathersit', 'temp', 'Pred_RF', 'Pred_GB'}));
