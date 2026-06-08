/// <reference path="http://code.jquery.com/jquery-1.9.1.js" />

// Tempo para recriar a sessão em segundos - 3 minutos, nesse caso
// se o tempo for menor ou igual ao valor dessa variável
// e o usuário estiver navegando na página, a sessão será recriada.
var tempoParaRecriar = 180;
var tempoSessao = 3600;   // Tempo da sessão em segundos - 60 minutos
var tempoAtual = tempoSessao;
var intervaloManterSessao = 60; // Intervalo em segundos para tentar manter a sessão quando próxima do vencimento
var ultimoKeepAlive = 0;
var acessos;
var telaBloqueada = false;
var spinner = $("<i class='fa fa-circle-o-notch fa-spin'></i>");
var seta = $("<i class='fa fa-arrow-right text-muted'></i>");

// [FIX] Variável para detecção de sleep/hibernação do PC
var ultimoTick = new Date().getTime();
var TOLERANCIA_SLEEP_MS = 3000; // 3 segundos de tolerância

// Atualiza o relógio exibido na tela de bloqueio.
var atualizarHora = function () {
    var today = new Date();
    var h = today.getHours();
    var m = today.getMinutes();
    var s = today.getSeconds();

    m = checkTime(m);
    s = checkTime(s);

    $('#time').html(h + ":" + m + ":" + s);
}

// Formata valores menores que 10 com zero à esquerda.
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

// Retorna se houve autorização temporária para remover a tela de bloqueio.
var autorizado = function () {
    if (localStorage.getItem("autorizado") === null) {
        localStorage.setItem("autorizado", false);
    }

    return JSON.parse(localStorage.getItem("autorizado"));
}

// Define autorização temporária após login bem-sucedido na tela de bloqueio.
var autorizar = function () {
    localStorage.setItem("autorizado", true);

    setTimeout(function () {
        localStorage.setItem("autorizado", false);
    }, 5000);
}

// Incrementa contador de atividade compartilhado entre abas e atualiza tempo restante.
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

// [FIX] Agenda a próxima verificação detectando sleep/hibernação pelo delta de tempo.
var bindTimeout = function () {
    setTimeout(function () {
        var agora = new Date().getTime();
        var delta = agora - ultimoTick;

        // Se o delta for muito maior que 1s, o PC estava em sleep/hibernação.
        // Ressincroniza o tempo pelo localStorage ao invés de continuar contando do ponto errado.
        if (delta > (1000 + TOLERANCIA_SLEEP_MS)) {
            console.log("Sleep/hibernação detectado. Ressincronizando sessão...");
            tempoAtual = pegarNovoTempoSessao();
            ultimoKeepAlive = 0; // força keepalive imediato na próxima verificação
        }

        ultimoTick = agora;
        verificaTempo();
    }, 1000);
}

// Lê o tempo de sessão salvo no localStorage com fallback para o valor padrão.
var pegarNovoTempoSessao = function () {
    var tempo = parseInt(localStorage.getItem("tempo"), 10);
    return isNaN(tempo) ? tempoSessao : tempo;
}

// Realiza keep-alive do servidor quando próximo de expirar, com limitação de intervalo.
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

// [FIX] Controla contagem regressiva, sincronização entre abas e bloqueio ao expirar.
// Corrige dessincronismo: salva tempo a cada tick e valida aba líder antes de matar sessão.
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

            // [FIX] Persiste o tempo restante a cada tick para todas as abas ficarem sincronizadas
            localStorage.setItem("tempo", tempoAtual);

            if (tempoAtual == 0) {
                // [FIX] Valida se esta é a aba "líder" antes de matar a sessão.
                // Evita que uma aba em background dispare matarSessao() indevidamente
                // quando outra aba já renovou o tempo no localStorage.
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

// Encerra a sessão no servidor e guarda dados necessários para novo login na tela bloqueada.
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

// Exibe mensagem de erro temporária na tela de bloqueio.
var mostrarErro = function (texto) {
    $("#esqueci-senha p").text(texto);
    if (!$("#esqueci-senha").is(":visible")) {
        $("#esqueci-senha").fadeIn();
        $("#esqueci-senha").delay(5000).fadeOut();
    }
}

// Troca o ícone do botão de login (seta/spinner).
var trocarIconeBotao = function (icone) {
    $("#btn-login-lockscreen").html(icone);
}

$("#btn-login-lockscreen").click(function () {
    if ($("[name='obLoginModel.Senha']").val().trim() == "") {
        mostrarErro("Você não digitou sua senha.");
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
                mostrarErro("Não foi possível efetuar o logon. Tente novamente mais tarde.");
                trocarIconeBotao(seta);
                $("#btn-login-lockscreen").prop("disabled", false);
            }
        );
    }
});

// Mostra a tela de bloqueio e impede rolagem da página principal.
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

// Remove a tela de bloqueio e reinicia o tempo de sessão no cliente.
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

// Limpa o campo de senha e reposiciona foco para nova tentativa.
var limparCampoSenha = function () {
    $("[name='obLoginModel.Senha']").val("");
    $("[name='obLoginModel.Senha']").focus();
}

// Trata o retorno do endpoint de confirmação de login da tela bloqueada.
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

// Chama endpoint de keep-alive para estender a sessão no servidor.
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

// [FIX] Ao voltar de aba inativa ou sleep, força ressincronização imediata.
// Reseta ultimoKeepAlive para garantir que o keepalive seja disparado
// e relê o tempo do localStorage para evitar contagem defasada.
$(document).on('visibilitychange', function () {
    if (!document.hidden) {
        ultimoKeepAlive = 0;
        tempoAtual = pegarNovoTempoSessao();
        manterSessaoSeNecessario();
    }
});