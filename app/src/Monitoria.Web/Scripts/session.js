/// <reference path="http://code.jquery.com/jquery-1.9.1.js" />

// Renew the session when the remaining time reaches this threshold and the user is active.
var tempoParaRecriar = 180;
var tempoSessao = 3600;   // Session duration in seconds.
var tempoAtual = tempoSessao;
var intervaloManterSessao = 60; // Minimum interval between keep-alive attempts.
var ultimoKeepAlive = 0;
var acessos;
var telaBloqueada = false;
var spinner = $("<i class='fa fa-circle-o-notch fa-spin'></i>");
var seta = $("<i class='fa fa-arrow-right text-muted'></i>");

// Sleep and hibernation detection.
var ultimoTick = new Date().getTime();
var TOLERANCIA_SLEEP_MS = 3000; // Three-second tolerance.

// Update the clock displayed on the lock screen.
var atualizarHora = function () {
    var today = new Date();
    var h = today.getHours();
    var m = today.getMinutes();
    var s = today.getSeconds();

    m = checkTime(m);
    s = checkTime(s);

    $('#time').html(h + ":" + m + ":" + s);
}

// Add a leading zero to values below ten.
var checkTime = function (i) {
    if (i < 10) {
        i = "0" + i;
    }
    return i;
}

$(document).ready(function () {
    localStorage.setItem("autorizado", false);
    adicionarAcesso(tempoSessao);
    bindTimeout();
});

// Return whether temporary authorization allows the lock screen to close.
var autorizado = function () {
    if (localStorage.getItem("autorizado") === null) {
        localStorage.setItem("autorizado", false);
    }

    return JSON.parse(localStorage.getItem("autorizado"));
}

// Grant temporary authorization after a successful lock-screen login.
var autorizar = function () {
    localStorage.setItem("autorizado", true);

    setTimeout(function () {
        localStorage.setItem("autorizado", false);
    }, 5000);
}

// Increment cross-tab activity and update the remaining time.
var adicionarAcesso = function (tempoRestante) {
    acessos = localStorage.getItem("acessos");

    if (acessos === null) {
        localStorage.setItem("acessos", 1);
    }
    else {
        localStorage.setItem("acessos", (parseInt(acessos, 10) + 1) % 101);
    }

    localStorage.setItem("tempo", tempoRestante);
}

// Schedule the next check and detect sleep through the elapsed-time delta.
var bindTimeout = function () {
    setTimeout(function () {
        var agora = new Date().getTime();
        var delta = agora - ultimoTick;

        // A large delta indicates sleep or hibernation; resynchronize from localStorage.
        if (delta > (1000 + TOLERANCIA_SLEEP_MS)) {
            console.log("Sleep or hibernation detected. Resynchronizing session...");
            tempoAtual = pegarNovoTempoSessao();
            ultimoKeepAlive = 0; // Force keep-alive on the next check.
        }

        ultimoTick = agora;
        verificaTempo();
    }, 1000);
}

// Read the session time from localStorage with a default fallback.
var pegarNovoTempoSessao = function () {
    var tempo = parseInt(localStorage.getItem("tempo"), 10);
    return isNaN(tempo) ? tempoSessao : tempo;
}

// Keep the server session alive near expiry with interval throttling.
var manterSessaoSeNecessario = function () {
    if (tempoAtual <= tempoParaRecriar && !telaBloqueada) {
        var agora = new Date().getTime();

        if ((agora - ultimoKeepAlive) >= (intervaloManterSessao * 1000)) {
            ultimoKeepAlive = agora;
            adicionarAcesso(tempoSessao);
            manterSessao();
        }
    }
}

// Control the countdown, cross-tab synchronization, and expiry lock.
var verificaTempo = function () {
    var acessosAtual = parseInt(localStorage.getItem("acessos"), 10);

    if (isNaN(acessosAtual)) {
        acessosAtual = 0;
    }

    if (telaBloqueada) {
        atualizarHora();
    }

    if (acessosAtual != acessos) {
        acessos = acessosAtual;
        tempoAtual = pegarNovoTempoSessao();
    }

    if (tempoAtual > 0) {
        if (tempoAtual == tempoSessao) {
            if (autorizado()) {
                removeLockScreen();
            }
        }

        if (!telaBloqueada) {
            --tempoAtual;

            // Persist the remaining time on every tick to keep tabs synchronized.
            localStorage.setItem("tempo", tempoAtual);

            if (tempoAtual == 0) {
                // Only the leader tab may expire the session after checking shared state.
                var acessosLS = parseInt(localStorage.getItem("acessos"), 10);
                if (acessosLS == acessos) {
                    try {
                        mostrarTelaBloqueio();
                        matarSessao();
                    }
                    catch (err) {
                        mostrarTelaBloqueio();
                    }
                }
            } else {
                manterSessaoSeNecessario();
            }
        }
    } else {
        if (autorizado()) {
            removeLockScreen();
        }
    }

    bindTimeout();
}

// End the server session and retain data required by the lock-screen login.
var matarSessao = function () {
    AjaxPadrao("/Intranet/MatarSessao",
        'POST',
        undefined,
        function (data) {
            if (data.Resultado == "sucesso") {
                $("#codigo-unidade").val(data.CodigoUnidade);
                $("#dados-sessao").val(data.Sessao);
            }
        },
        function (erro) { }
    );
}

// Display a temporary lock-screen error.
var mostrarErro = function (texto) {
    $("#esqueci-senha p").text(texto);
    if (!$("#esqueci-senha").is(":visible")) {
        $("#esqueci-senha").fadeIn();
        $("#esqueci-senha").delay(5000).fadeOut();
    }
}

// Toggle the login button icon between arrow and spinner.
var trocarIconeBotao = function (icone) {
    $("#btn-login-lockscreen").html(icone);
}

$("#btn-login-lockscreen").click(function () {
    if ($("[name='obLoginModel.Senha']").val().trim() == "") {
        mostrarErro("Enter your password.");
    }
    else {
        $(this).prop("disabled", true);
        trocarIconeBotao(spinner);

        AjaxPadrao("/Intranet/ConfirmaLogin",
            'POST',
            {
                obLoginModel: {
                    Usuario: $("[name='obLoginModel.Usuario']").val(),
                    Senha: $("[name='obLoginModel.Senha']").val()
                },
                codigoUnidade: parseInt($("#codigo-unidade").val()),
                dadosSessao: $("#dados-sessao").val()
            },
            function (data) {
                loginCorreto(data);
                trocarIconeBotao(seta);
                $("#btn-login-lockscreen").prop("disabled", false);
            },
            function (erro) {
                mostrarErro("Could not sign in. Try again later.");
                trocarIconeBotao(seta);
                $("#btn-login-lockscreen").prop("disabled", false);
            }
        );
    }
});

// Show the lock screen and prevent the main page from scrolling.
var mostrarTelaBloqueio = function () {
    telaBloqueada = true;
    adicionarAcesso(1);

    $("html").css("overflow-y", "hidden");

    if ($("body").hasClass("show-menu")) {
        document.getElementById("close-button").click();
    }

    var altura = parseInt($("#lockscreen").css("height"));

    $("#lockscreen").css("opacity", "0");
    $("#lockscreen").css("height", "0");
    $("#lockscreen").css("display", "block");

    $("#lockscreen").animate({
        height: $(window).innerHeight(),
        opacity: 1
    },
        400,
        "swing",
        function () {
            $("[name='obLoginModel.Senha']").focus();
        });

    $(window).triggerHandler("resize");
}

// Remove the lock screen and reset the client-side session timer.
var removeLockScreen = function () {
    $("#lockscreen").animate({
        height: 0,
        opacity: 0
    }, 400,
        "swing",
        function () {
            $(this).css("display", "none");
            $("html").removeAttr("style");
            $("#form-login-lockscreen").find("[name=\"obLoginModel.Senha\"]").val("");
        });

    adicionarAcesso(tempoSessao);
    telaBloqueada = false;
}

$(window).resize(function () {
    $("#lockscreen").height($(window).innerHeight());
    $("#campos-lockscreen").css("top", $("#lockscreen").height() / 2 - $("#campos-lockscreen").height() / 2);
});

// Clear the password field and restore focus for another attempt.
var limparCampoSenha = function () {
    $("[name='obLoginModel.Senha']").val("");
    $("[name='obLoginModel.Senha']").focus();
}

// Handle the lock-screen login confirmation response.
var loginCorreto = function (data) {
    var resposta = data.Resultado;

    if (resposta != undefined) {
        var frase = data.Frase;

        switch (resposta) {
            case "sucesso":
                $("#dados-sessao").val("");
                autorizar();
                removeLockScreen();
                break;
            case "bloqueado":
            case "erro":
            case "ultimaTentativa":
            case "incorreto":
                limparCampoSenha();
                mostrarErro(frase);
                break;
        }
    }
}

$("#form-login-lockscreen").submit(function () {
    return false;
});

$("[name='obLoginModel.Senha']").keypress(function (e) {
    var code = e.keyCode || e.which;
    if (code == 13 && !$("#btn-login-lockscreen").prop("disabled")) {
        $("#btn-login-lockscreen").triggerHandler("click");
    }
});

$(document).ajaxComplete(function (event, xhr, settings) {
    if (settings.url != "/Intranet/ConfirmaLogin" && settings.url != "/Intranet/MatarSessao" && settings.url != "/Intranet/ManterSessao") {
        tempoAtual = tempoSessao;
        adicionarAcesso(tempoSessao);
    }
});

$("#legado-frame").load(function () {
    adicionarAcesso(tempoSessao);
    manterSessao();
});

$("#menu-bloquear").click(function () {
    mostrarTelaBloqueio();
    matarSessao();
    adicionarAcesso(1);
});

// Call the keep-alive endpoint to extend the server session.
var manterSessao = function () {
    AjaxPadrao(
        "/Intranet/ManterSessao",
        'POST',
        undefined,
        function () { },
        function () { }
    );
}

$('*').bind('mousemove click mouseup mousedown keydown keypress keyup submit change mouseenter scroll resize dblclick', function () {
    manterSessaoSeNecessario();
});

// Resynchronize immediately after returning from an inactive tab or sleep.
$(document).on('visibilitychange', function () {
    if (!document.hidden) {
        ultimoKeepAlive = 0;
        tempoAtual = pegarNovoTempoSessao();
        manterSessaoSeNecessario();
    }
});
