*** Settings ***
Documentation    Набор тестов для автубана и публикации отзывов.
Library    SeleniumLibrary
Library    Collections
Library    String

*** Variables ***
${BROWSER}    chrome
${SITE}    https://app.shoppilot.ru/auth/users/sign_in
${LOGIN}    birukov@rbt.ru
${PASS}    782dofler**

${LOGIN_INPUT}    xpath=//input[contains(@class, "md-input") and contains(@type, "email")]
${PASS_INPUT}    xpath=//input[contains(@class, "md-input") and contains(@type, "password")]
${REV}                              xpath=//span[text()='Отзывы']/ancestor::a
${UNDER_REVIEW}                     xpath=//a[contains(@class, 'facet-term')]//span[contains(text(), 'На проверке')]/ancestor::a

# Правильные локаторы на основе вашего HTML
${БЛОК_ОТЗЫВА}                      css=md-card-content.review-card-content
${КНОПКА_ЗАБАНИТЬ}                  css=button[sp-mixpanel-track="Ban Review"]
${КНОПКА_ОПУБЛИКОВАТЬ}              css=button[sp-mixpanel-track="Publish Review"]
${ТЕКСТ_ОТЗЫВА}                     css=dd.review-text-content p, dd.review-text-content
${LOGIN_IN_BUTTON}                  xpath=//button[normalize-space(text())='Войти']

# Минимальное количество символов в отзыве
${МИНИМАЛЬНАЯ_ДЛИНА}    10

*** Keywords ***
Precondition: Open Browser CHROME
    [Documentation]    Открыть браузер
    Open Browser    url=${SITE}    browser=${BROWSER}
    Maximize Browser Window

Poscondition: Close Browser
    [Documentation]    Закрыть браузер
    Close Browser

Not Authorization
    [Documentation]    Авторизуется только если видит кнопку "Войти"
    [Arguments]    ${логин}=${LOGIN}    ${пароль}=${PASS}
    
    # Проверяем наличие кнопки
    ${NEED_AUTHORIZATION}=    Run Keyword And Return Status
    ...    Wait Until Element Is Visible    ${LOGIN_IN_BUTTON}     3s
    
    Return From Keyword If    not ${NEED_AUTHORIZATION}
    Log    Требуется авторизация
    
    # вводим данные
    Input Text    ${LOGIN_INPUT}    ${логин}
    Input Password    ${PASS_INPUT}    ${пароль}
    Click Element    ${LOGIN_IN_BUTTON}

Go To Reviews
    [Documentation]    Перейти к отзывам "на проверке"
    Wait Until Element Is Visible    ${REV}    timeout=10s
    Click Element    ${REV}
    Wait Until Element Is Visible    ${UNDER_REVIEW}     timeout=10s
    Click Element    ${UNDER_REVIEW}

Reviews list To Ban
    [Documentation]    Собрать все кнопки "забанить" на странице и кликнуть на них
    [Arguments]    ${лимит}=500
    
    # Ждем загрузки
    Wait Until Page Contains Element    ${КНОПКА_ЗАБАНИТЬ}    10s
    
    ${обработано}=    Set Variable    0
    ${нажатий_на_странице}=    Set Variable    0
    
    FOR    ${index}    IN RANGE    0    ${лимит}
        ${номер}=    Evaluate    ${index} + 1
        ${нажатий_на_странице}=    Evaluate    ${нажатий_на_странице} + 1
        
        Log    Попытка блокировки отзыва №${номер} (на стр: ${нажатий_на_странице}/10)
        
        # Используем JavaScript с индексом
        ${js_результат}=    Execute JavaScript
        ...    var buttons = document.querySelectorAll('button[sp-mixpanel-track="Ban Review"]');
        ...    if (buttons.length <= ${index}) {
        ...        return 'NO_BUTTONS';
        ...    }
        ...    buttons[${index}].click();
        ...    return 'CLICKED';
        
        IF    $js_результат == 'NO_BUTTONS'
            Log    Кнопок больше нет (нужна кнопка №${номер}, всего: ${index})
            Exit For Loop
        ELSE IF    $js_результат == 'CLICKED'
            Log    ✓ Отзыв №${номер} заблокирован
        ELSE
            Log    ✗ Не удалось заблокировать отзыв №${номер}
        END
        
        # Пауза для обработки
        Sleep    1.5s
        
        # Прокрутка
        Execute JavaScript    window.scrollBy(0, window.innerHeight * 0.1);
        Sleep    0.5s
        
        ${обработано}=    Evaluate    ${обработано} + 1
        
        # Перезагрузка после 10 нажатий
        IF    ${нажатий_на_странице} >= 10
            Log    Достигнут лимит 10 нажатий на странице, перезагружаю...
            Reload Page
            Wait Until Page Contains Element    ${КНОПКА_ЗАБАНИТЬ}    10s
            ${нажатий_на_странице}=    Set Variable    0
            Log    Страница перезагружена, продолжаем...
        END
    END
    
    Log    Готово! Заблокировано отзывов: ${обработано} из ${лимит}

Проверить текст на русские маты
    [Arguments]    ${текст}
    [Documentation]    Проверяет текст на наличие русской ненормативной лексики
    
    ${текст_нижний}=    Convert To Lower Case    ${текст}
    
    # Основные матерные слова
    @{мат_слова}=    Create List
    ...    бля    блять    блядь    г***
    ...    хуй    хуё    хуя    хуе
    ...    пизд    пиздец    китайщина
    ...    еба    ёба    ебу    ёбу
     ...    г...    Г...    Х...    х...    говно
    ...    сука    сучка    Х***    ****
    ...    гандон    мудак    лох    чмо    фуфел
    ...    пидор    пидорас    жопа    срань    гомосек
    ...    ДНС    днс    Вайлдберрис    маркет    яндексмаркет
    ...    ОЗОН    Азон    ozon    azon    яндекс    озон
    ...    Валберис    Wildberries    Ягодки    Маркетплейс    Вб    Wb
    
    # Проверяем каждое слово
    FOR    ${мат_слово}    IN    @{мат_слова}
        ${содержит}=    Run Keyword And Return Status
        ...    Should Contain    ${текст_нижний}    ${мат_слово}
        
        Return From Keyword If    ${содержит}    ${True}
    END
    
    [Return]    ${False}

Auto Moderate Reviews
    [Documentation]    Автоматическая модерация отзывов: проверка на маты и публикация/бан
    [Arguments]    ${лимит}=100
    
    # Ждем загрузки
    Wait Until Page Contains Element    ${БЛОК_ОТЗЫВА}    10s
    Sleep    2s
    
    ${обработано}=    Set Variable    0
    ${опубликовано}=    Set Variable    0
    ${забанено}=    Set Variable    0
    ${нажатий_на_странице}=    Set Variable    0
    
    FOR    ${index}    IN RANGE    0    ${лимит}
        ${номер}=    Evaluate    ${index} + 1
        ${нажатий_на_странице}=    Evaluate    ${нажатий_на_странице} + 1
        
        Log    Обработка отзыва №${номер} (на стр: ${нажатий_на_странице}/10)
        
        # Прокручиваем к отзыву
        Execute JavaScript
        ...    var cards = document.querySelectorAll('md-card-content.review-card-content');
        ...    if (cards.length > ${index}) {
        ...        cards[${index}].scrollIntoView({behavior: 'smooth', block: 'center'});
        ...    }
        Sleep    0.5s
        
        # Получаем текст отзыва
        ${текст_отзыва}=    Execute JavaScript
        ...    var cards = document.querySelectorAll('md-card-content.review-card-content');
        ...    if (cards.length <= ${index}) return 'NO_CARDS';
        ...    var textElement = cards[${index}].querySelector('dd.review-text-content p, dd.review-text-content');
        ...    if (!textElement) return 'NO_TEXT';
        ...    return textElement.textContent || textElement.innerText;
        
        IF    $текст_отзыва == 'NO_CARDS'
            Log    Карточек отзывов больше нет
            Exit For Loop
        END
        
        IF    $текст_отзыва == 'NO_TEXT'
            Log    Не удалось найти текст отзыва №${номер}
            Continue For Loop
        END
        
        # Проверяем длину отзыва
        ${длина_текста}=    Get Length    ${текст_отзыва}
        ${короткий_отзыв}=    Evaluate    ${длина_текста} < ${МИНИМАЛЬНАЯ_ДЛИНА}
        
        IF    ${короткий_отзыв}
            Log    Отзыв №${номер} слишком короткий (${длина_текста} символов) - БАНИМ
            # Бан через JavaScript
            ${результат}=    Execute JavaScript
            ...    var banButtons = document.querySelectorAll('button[sp-mixpanel-track="Ban Review"]');
            ...    if (banButtons.length > ${index}) {
            ...        banButtons[${index}].click();
            ...        return 'BANNED_SHORT';
            ...    }
            ...    return 'NO_BAN_BUTTON';
            
            IF    $результат == 'BANNED_SHORT'
                ${забанено}=    Evaluate    ${забанено} + 1
                Log    ✓ Короткий отзыв №${номер} забанен (${длина_текста} символов)
            ELSE
                Log    ✗ Не удалось забанить короткий отзыв №${номер}
            END
        ELSE
            # Проверяем на маты (только если отзыв не короткий)
            ${содержит_мат}=    Проверить текст на русские маты    ${текст_отзыва}
            
            IF    ${содержит_мат}
                Log    Отзыв №${номер} содержит мат - БАНИМ
                # Бан через JavaScript
                ${результат}=    Execute JavaScript
                ...    var banButtons = document.querySelectorAll('button[sp-mixpanel-track="Ban Review"]');
                ...    if (banButtons.length > ${index}) {
                ...        banButtons[${index}].click();
                ...        return 'BANNED_MAT';
                ...    }
                ...    return 'NO_BAN_BUTTON';
                
                IF    $результат == 'BANNED_MAT'
                    ${забанено}=    Evaluate    ${забанено} + 1
                    Log    ✓ Отзыв №${номер} забанен (мат)
                ELSE
                    Log    ✗ Не удалось забанить отзыв №${номер}
                END
            ELSE
                Log    Отзыв №${номер} чистый - ПУБЛИКУЕМ
                # Публикация через JavaScript
                ${результат}=    Execute JavaScript
                ...    var pubButtons = document.querySelectorAll('button[sp-mixpanel-track="Publish Review"]');
                ...    if (pubButtons.length > ${index}) {
                ...        pubButtons[${index}].click();
                ...        return 'PUBLISHED';
                ...    }
                ...    return 'NO_PUBLISH_BUTTON';
                
                IF    $результат == 'PUBLISHED'
                    ${опубликовано}=    Evaluate    ${опубликовано} + 1
                    Log    ✓ Отзыв №${номер} опубликован (${длина_текста} символов)
                ELSE
                    Log    ✗ Не удалось опубликовать отзыв №${номер}
                END
            END
        END
        
        ${обработано}=    Evaluate    ${обработано} + 1
        
        # Пауза для обработки
        Sleep    1.5s
        
        # Прокрутка
        Execute JavaScript    window.scrollBy(0, window.innerHeight * 0.15);
        Sleep    0.5s
        
        # Перезагрузка после 10 нажатий
        IF    ${нажатий_на_странице} >= 10
            Log    Достигнут лимит 10 нажатий на странице, перезагружаю...
            Reload Page
            Wait Until Page Contains Element    ${БЛОК_ОТЗЫВА}    10s
            ${нажатий_на_странице}=    Set Variable    0
            Sleep    2s
            Log    Страница перезагружена, продолжаем...
        END
    END
    
    Log    ========== ИТОГ ==========
    Log    Всего обработано: ${обработано} отзывов
    Log    Опубликовано: ${опубликовано}
    Log    Забанено: ${забанено}

Simple Auto Moderate
    [Documentation]    Простая автоматическая модерация
    [Arguments]    ${лимит}=100
    
    Sleep    3s
    
    ${обработано}=    Set Variable    0
    ${опубликовано}=    Set Variable    0
    ${забанено}=    Set Variable    0
    
    FOR    ${index}    IN RANGE    0    ${лимит}
        ${номер}=    Evaluate    ${index} + 1
        
        Log    Попытка обработки отзыва №${номер}
        
        # Получаем текст отзыва
        ${текст}=    Execute JavaScript
        ...    var cards = document.querySelectorAll('md-card-content.review-card-content');
        ...    if (cards.length <= ${index}) return 'END';
        ...    var textEl = cards[${index}].querySelector('dd.review-text-content p, dd.review-text-content');
        ...    return textEl ? textEl.textContent : '';
        
        # Проверяем, закончились ли отзывы
        ${конец}=    Evaluate    '${текст}' == 'END'
        Exit For Loop If    ${конец}
        
        # Пропускаем если текст пустой
        ${пустой}=    Evaluate    '${текст}' == ''
        Continue For Loop If    ${пустой}
        
        # Проверяем длину отзыва
        ${длина_текста}=    Get Length    ${текст}
        ${короткий_отзыв}=    Evaluate    ${длина_текста} < ${МИНИМАЛЬНАЯ_ДЛИНА}
        
        IF    ${короткий_отзыв}
            Log    Короткий (${длина_текста} символов): баним отзыв №${номер}
            Execute JavaScript
            ...    var buttons = document.querySelectorAll('button[sp-mixpanel-track="Ban Review"]');
            ...    if (buttons.length > ${index}) buttons[${index}].click();
            ${забанено}=    Evaluate    ${забанено} + 1
        ELSE
            # Проверяем на маты (только если отзыв не короткий)
            ${текст_нижний}=    Convert To Lower Case    ${текст}
            
            # Простая проверка
            ${содержит_мат}=    Evaluate
            ...    'бля' in '${текст_нижний}' or 'хуй' in '${текст_нижний}' or 'пизд' in '${текст_нижний}' or 'еба' in '${текст_нижний}' or 'сука' in '${текст_нижний}'
            
            IF    ${содержит_мат}
                Log    МАТ: баним отзыв №${номер}
                Execute JavaScript
                ...    var buttons = document.querySelectorAll('button[sp-mixpanel-track="Ban Review"]');
                ...    if (buttons.length > ${index}) buttons[${index}].click();
                ${забанено}=    Evaluate    ${забанено} + 1
            ELSE
                Log    ЧИСТО: публикуем отзыв №${номер}
                Execute JavaScript
                ...    var buttons = document.querySelectorAll('button[sp-mixpanel-track="Publish Review"]');
                ...    if (buttons.length > ${index}) buttons[${index}].click();
                ${опубликовано}=    Evaluate    ${опубликовано} + 1
            END
        END
        
        ${обработано}=    Evaluate    ${обработано} + 1
        Sleep    1s
        
        # Прокрутка
        Execute JavaScript    window.scrollBy(0, 250);
        Sleep    0.5s
        
        # Перезагрузка каждые 10
        Run Keyword If    ${номер} % 10 == 0
        ...    Run Keywords
        ...    Reload Page
        ...    AND
        ...    Sleep    3s
    END
    
    Log    Итог: ${обработано} отзывов, ${опубликовано} опубликовано, ${забанено} забанено