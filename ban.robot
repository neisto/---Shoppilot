*** Settings ***
Documentation    Набор тестов для проверки функциональности сайта Leran.
Resource    shoppilot.resource
Test Setup    Precondition: Open Browser CHROME
Test Teardown    Poscondition: Close Browser


*** Test Cases ***
Open site and start ban
    [Documentation]    Находит все кнопки "Забанить" и кликает на них по очереди
    Not Authorization
    Go To Reviews
    FOR    ${i}    IN RANGE    20
        Reviews list To Ban
    END

Тест автоматической модерации отзывов
    [Documentation]    Проверяет отзывы на маты и автоматически модерирует
    Not Authorization
    Go To Reviews
    FOR    ${i}    IN RANGE    100
        Auto Moderate Reviews
    END
