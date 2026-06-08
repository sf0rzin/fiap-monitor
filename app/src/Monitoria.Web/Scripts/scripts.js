///<reference path="http://code.jquery.com/jquery-1.9.1.js" />

$.fn.extend({
    serializar: function () {
        var o = {};
        var a = this.serializeArray();
        $.each(a, function () {
            if (o[this.name] !== undefined) {
                if (!o[this.name].push) {
                    o[this.name] = [o[this.name]];
                }
                o[this.name].push(this.value || '');
            } else {
                o[this.name] = this.value || '';
            }
        });
        return o;
    },
    popular: function (objeto) {
        return this.each(function () {
            for (var prop in objeto) {
                $(this).find("[name='" + prop + "']").val(objeto[prop]);
            }
        });
    },
    focarPrimeiroCampo: function () {
        return this.find("input[type='text']:visible:enabled, textarea:visible:enabled").first().focus();
    },
    desabilitarCarregando: function (texto) {
        return this.each(function () {
            if (texto) {
                if (this.lastChild == null) {
                    this.value = texto;
                }
                else {
                    this.lastChild.nodeValue = texto;
                }
            }
            else {
                var textoBotao = this.textContent || this.innerText;
                var textoValue = this.value;
                var palavrasBotao = textoBotao == "" ? textoValue.split(" ") : textoBotao.split(" ");

                palavrasBotao[palavrasBotao.length - 1] = palavrasBotao[palavrasBotao.length - 1].replace("...", "");

                for (var i = 0; i < palavrasBotao.length; i++) {
                    if (palavrasBotao[i].substr(palavrasBotao[i].length - 3) == "ndo") {
                        palavrasBotao[i] = palavrasBotao[i].substr(0, palavrasBotao[i].length - 3) + "r";
                        break;
                    }
                }

                if (textoBotao != "") {
                    this.lastChild.nodeValue = palavrasBotao.join(" ");
                }
                else {
                    this.value = palavrasBotao.join(" ");
                }
            }

            this.removeAttribute("disabled");
        });
    },
    habilitarCarregando: function (texto) {
        return this.each(function () {
            if (texto) {
                if (this.lastChild == null) {
                    this.value = texto;
                }
                else {
                    this.lastChild.nodeValue = texto;
                }
            }
            else {
                var textoBotao = this.textContent || this.innerText;
                var textoValue = this.value;
                var palavrasBotao = textoBotao == "" ? textoValue.split(" ") : textoBotao.split(" ");

                for (var i = 0; i < palavrasBotao.length; i++) {
                    if (palavrasBotao[i].substr(palavrasBotao[i].length - 1).toLowerCase() == "r") {
                        palavrasBotao[i] = palavrasBotao[i].substr(0, palavrasBotao[i].length - 1) + "ndo";
                        break;
                    }
                }
                palavrasBotao[palavrasBotao.length - 1] = palavrasBotao[palavrasBotao.length - 1] + "...";

                if (textoBotao != "") {
                    this.lastChild.nodeValue = palavrasBotao.join(" ");
                }
                else {
                    this.value = palavrasBotao.join(" ");
                }
            }

            this.setAttribute("disabled", "disabled");
        });
    },
    removerErros: function () {
        return this.each(function () {
            $(this).validate().resetForm();
            $(this).find("[data-valmsg-summary=true]").removeClass("validation-summary-errors").addClass("validation-summary-valid").find("ul").empty();
            $(this).find('.field-validation-error').removeClass('field-validation-error').addClass('field-validation-valid');
            $(this).find('.input-validation-error').removeClass('input-validation-error').addClass('valid');
        });
    },
    mostrarSpinner: function (texto) {
        return this.each(function () {
            this.innerHTML = "<div class='spinner'><div class='double-bounce1'></div><div class='double-bounce2'></div><small>" + (texto ? texto : "carregando") + "..</small></div>";
        });
    },
    mostrarErro: function (texto) {
        return this.each(function () {
            this.innerHTML = "<p style='border: none; text-align: center; width: 100%; font-size: 16px; font-weight: bold; padding-top: 40px;padding-bottom: 40px;'>" + (texto ? texto : "Ops! Ocorreu um erro.") + "</p>";
        });
    },
    carregarPartial: function (url, parametros, fnSucesso, fnErro, textoCarregando) {
        return this.each(function () {
            var elementoAtual = this;

            $.ajax({
                type: "GET",
                url: url,
                data: parametros,
                cache: false,
                beforeSend: function () {
                    $(elementoAtual).mostrarSpinner(textoCarregando);
                },
                success: function (data) {
                    if (data) {
                        elementoAtual.innerHTML = data;

                        if (fnSucesso)
                            fnSucesso();
                    }
                    else {
                        $(elementoAtual).mostrarErro();

                        if (fnErro)
                            fnErro();
                    }
                },
                error: function () {
                    $(elementoAtual).mostrarErro();

                    if (fnErro)
                        fnErro();
                }
            });
        });
    }
});

$.fn.center = function () {
    this.css("position", "absolute");
    this.css("top", Math.max(0, (($(window).height() - $(this).outerHeight()) / 2) +
            $(window).scrollTop()) - 30 + "px");
    this.css("left", Math.max(0, (($(window).width() - $(this).outerWidth()) / 2) +
            $(window).scrollLeft()) + "px");
    return this;
}


$(function () {
    // Menu de troca de unidade
    $(document).on("click", ".lista-unidade", function () {
        var codigoUnidade = $(this).attr("data-unidade");
        $("#Codigo").val(codigoUnidade);
        $("#CodigoUnidadeMenuPrincipal").val(codigoUnidade);
        $("#frm-unidade").submit();

        return false;
    });

    // Clica no link dentro do li quando o li é clicado no menu
    $(document).on("click", ".modulo-menu", function (e) {
        if (!$(e.target).hasClass("add-favoritos") && !$(e.target).hasClass("fa-star") && !$(e.target).hasClass("fa-star-o")) {
            $(this).find("a").first().click();
        }
    });

    // Abre um sistema legado
    $(document).on("click", ".sistema-legado", function () {
        var $this = $(this);
        var codigoModulo = $this.attr("data-codigo-modulo");

        if (codigoModulo) {
            $.post("/Intranet/Log", { codigoSistemaModulo: $this.attr("data-codigo-modulo") });
        }

        $("#CodigoUnidadeMenuPrincipal").val($this.attr("href"));
        $("#frm-unidade").attr("action", "/legado");
        $("#frm-unidade").attr("target", $this.attr('target'));
        $("#frm-unidade").submit();

        return false;
    });

    // Abre um sistema .NET
    $(document).on("click", ".link-menu", function () {
        var $this = $(this);
        var codigoModulo = $this.attr("data-codigo-modulo");

        if (codigoModulo) {
            $.post("/Intranet/Log", { codigoSistemaModulo: $this.attr("data-codigo-modulo") });
        }

        window.open($this.attr("href"), $this.attr("target"));

        return false;
    });

    // Abre a pesquisa quando a lupa do topo da página é clicada
    $(document).on("focus", "#txt-pesquisa-header", function () {
        $("a[href='#menu-pesquisa']").click();

        if (!$("body").hasClass("open-menu-principal")) {
            $("a.btn-open-menu-principal").click();
        }
    });

    // Toooltip
    $('[data-toggle="tooltip"]').tooltip();


    $(document).ajaxStop(function () {
        $('[data-toggle="tooltip"]').tooltip();
    });

    $(".center").center();

    // Centraliza verticalmente na página os itens com a classe "center" e ajusta tamanho dos 
    // itens do menu para não quebrar quando a janela for redimensionada
    $(window).resize(function () {
        $(".center").center();

        $(".sub-lista-item-block:visible").each(function () {
            $(this).closest(".lista-item-block").height($(this).outerHeight() + 30);
        });
    });

    //*************************
    // MENU
    //*************************


    //  Abre menu
    $('.btn-open-menu-principal').click(function () {
        $('.menu-principal').fadeIn(500);

        $('body').addClass('open-menu-principal');
        $("#morphsearch").hide();

        if (sessionStorage.submenusAbertos) {
            var codigosSalvos = sessionStorage.submenusAbertos.split(",");

            codigosSalvos.forEach(function (c) {
                $(".submenu[data-codigo-submenu='" + c + "']").click();
            });
        }

        if (sessionStorage.scrollTopSecaoMenu) {
            $(sessionStorage.secaoMenu).scrollTop(parseInt(sessionStorage.scrollTopSecaoMenu));
        }
    });


    function fecharMenu() {
        $('.menu-principal').fadeOut(500);
        $('body').removeClass('open-menu-principal');
        $("#morphsearch").show();
        $("main").removeAttr("style");
    }

    // Close
    $(".js-fecha-menu").click(function () {
        fecharMenu();
    });


    // Close - Esc
    $(document).bind('keydown', function (e) {
        if (e.which == 27) {
            fecharMenu();
        }
    });

    $(document).on("click", "a[href='#menu-pesquisa']", function () {
        setTimeout(function () {
            $("#pesquisa-menu-pesquisa").select();
        }, 500);

        if (!$("#pesquisa-menu-pesquisa").val() || $("#pesquisa-menu-pesquisa").val().trim().length == 0) {
            $("#resultado-pesquisa-menu-pesquisa").carregarPartial("/Pesquisa/PesquisaPadrao");
        }
    });

    // Hover Favoritos
    $(document).on("mouseenter", ".lista-item-block li, .sub-lista-item-block li", function () {
        if (!$(this).hasClass("is-active")) {
            $(this).addClass("f-active");
        }
    });

    $(document).on("mouseleave", ".lista-item-block li, .sub-lista-item-block li", function () {
        $(this).removeClass("f-active");
    });

    $(".menu-top a, .menu-bottom a").click(function () {
        var $this = $(this);
        var href = $this.attr("href");

        if (href) {
            $(".js-troca-menu").fadeOut().promise().then(function () {
                $(href).fadeIn();

                if (sessionStorage.secaoMenu != href) {
                    sessionStorage.secaoMenu = href;
                    $(href).trigger("scroll");

                    if (href.toLowerCase() != "#menu-principal") {
                        sessionStorage.removeItem("submenusAbertos");
                    }
                    else {
                        var codigosSalvos = [];

                        $(".submenu.is-active").each(function () {
                            codigosSalvos.push($(this).data("codigo-submenu"));
                        });

                        sessionStorage.submenusAbertos = codigosSalvos.join(",");
                    }
                }
            });

            $(".menu-top a, .menu-bottom a").removeClass("is-active");
            $this.addClass("is-active");
        }
    });

    atualizarFavoritos();

    if (!sessionStorage.secaoMenu) {
        if ($("#menu-favoritos").find(".fa-star").length - 1 > 0) {
            $("a[href='#menu-favoritos']").click();
        }
    }
    else {
        $("a[href='" + sessionStorage.secaoMenu + "").click();
    }

    function pesquisar(termo) {
        if (termo) {
            $("#pesquisa-menu-pesquisa").val(termo);
        }
        else {
            termo = $("#pesquisa-menu-pesquisa").val();
        }

        if (termo.length) {
            $("#resultado-pesquisa-menu-pesquisa").carregarPartial("/Pesquisa/PesquisaSistema", { sistema: termo });
        }
        else {
            $("#resultado-pesquisa-menu-pesquisa").carregarPartial("/Pesquisa/PesquisaPadrao");
        }
    }

    $("body").on("click", "#botao-pesquisa-menu-pesquisa", function () {
        pesquisar();
    });

    $("body").on("keyup", "#pesquisa-menu-pesquisa", function (e) {
        if (e.which == 13 || e.keyCode == 13) {
            pesquisar();
        }
    });

    $("body").on("click", "#botao-pesquisa-menu-principal", function () {
        pesquisar($("#pesquisa-menu-principal").val());
        $("a[href='#menu-pesquisa']").click();
    });

    $("body").on("keyup", "#pesquisa-menu-principal", function (e) {
        if (e.which == 13 || e.keyCode == 13) {
            pesquisar($("#pesquisa-menu-principal").val());
            $("a[href='#menu-pesquisa']").click();
        }
    });

    $("body").on("keydown", function () {
        if ($("#menu-principal").is(":visible") && !$("#pesquisa-menu-principal").is(":focus") && !$("#lockscreen").is(":visible")) {
            $("#pesquisa-menu-principal").select();
            $("#pesquisa-menu-principal").focus();
        }
    });

    function exibirMensagemFavorito() {
        if (!$(".status-favoritos").is(":visible")) {
            $(".status-favoritos").slideDown().delay(3000).slideUp();
        }
    }


    $("body").on("click", ".add-favoritos:not([disabled])", function () {
        var $this = $(this);
        var codigoModulo = $this.closest("li").find("a").data("codigo-modulo");
        var favorito = $this.attr("data-favorito").toLowerCase();

        $this.attr("disabled", "disabled");

        if (favorito == "true") {
            var $liModuloMenuPrincipal = $("#itens-menu-principal").find("[data-codigo-modulo='" + codigoModulo + "']").parent();

            $liModuloMenuPrincipal.find("span.add-favoritos").attr("data-favorito", "false");
            $liModuloMenuPrincipal.find("i.fa").removeClass("fa-star").addClass("fa-star-o");

            $.post("/Intranet/RemoverFavorito", { codigoModulo: codigoModulo }, function (data) {
                if (data && data.valid) {
                    $this.removeAttr("disabled");
                    $(".status-favoritos").text("Removido dos favoritos");
                    $(".status-favoritos").addClass("save").removeClass("remover");
                    atualizarFavoritos();
                }
                else {
                    $(".status-favoritos").text("Ops! Ocorreu um erro");
                    $(".status-favoritos").addClass("remover").removeClass("save");
                }

                exibirMensagemFavorito();
            }).fail(function () {
                $(".status-favoritos").text("Ops! Ocorreu um erro");
                $(".status-favoritos").addClass("remover").removeClass("save");
                exibirMensagemFavorito();
            });
        }
        else {
            $this.attr("data-favorito", "true");
            $this.find("i").removeClass("fa-star-o").addClass("fa-star");

            $.post("/Intranet/AdicionarFavorito", { codigoModulo: codigoModulo }, function (data) {
                if (data && data.valid) {
                    $this.removeAttr("disabled");
                    $(".status-favoritos").text("Adicionado aos favoritos");
                    $(".status-favoritos").addClass("save").removeClass("remover");
                    atualizarFavoritos();
                }
                else {
                    $(".status-favoritos").text("Ops! Ocorreu um erro");
                    $(".status-favoritos").addClass("remover").removeClass("save");
                }

                exibirMensagemFavorito();
            }).fail(function () {
                $(".status-favoritos").text("Ops! Ocorreu um erro");
                $(".status-favoritos").addClass("remover").removeClass("save");
                exibirMensagemFavorito();
            });
        }
    });

    //
    // Menu Principal
    //
    $("a[href='#menu-favoritos']").click(function () {
        atualizarQuantidadeFavoritos();
    });

    $("a[href='#menu-trocar-usuario']").click(function () {
        setTimeout(function () {
            $("#NomeUsuario").select();
        }, 500);
    });


    $("body").on("click", ".submenu", function (e) {
        if (!$(e.target).hasClass("btn-voltar") && !$(e.target).hasClass("ion-arrow-left-a")) {
            var titulo = $(this).find("a").first().text();
            var $elementoTitulo = $(this).closest(".item-block").find(".titulo-submenu");
            var $this = $(this);

            $elementoTitulo.fadeIn();
            $elementoTitulo.text(titulo);
            $this.addClass("is-active");

            $this.find(".sub-lista-item-block").css("margin", "-33px 0 0 -10px").css("background", "none");
            $this.find(".sub-lista-item-block").show();
            $this.parent().find("> li").not($this).hide();
            $this.parent().height($this.find(".sub-lista-item-block").outerHeight() + 30);

            if (!sessionStorage.submenusAbertos) {
                sessionStorage.submenusAbertos = $this.data("codigo-submenu");
            }
            else {
                var codigosSalvos = sessionStorage.submenusAbertos.split(",");
                var codigoClicado = String($this.data("codigo-submenu"));

                if (codigosSalvos.indexOf(codigoClicado) < 0) {
                    codigosSalvos.push(codigoClicado);
                }

                sessionStorage.submenusAbertos = codigosSalvos.join(",");
            }
        }
    });

    $("body").on("click", ".btn-voltar, .btn-voltar > .ion-arrow-left-a", function () {
        var $this = $(this);
        var $divCategoriaPai = $this.closest(".item-block");
        var $botaoSubmenu = $this.closest(".submenu");
        var posicaoCategoriaPai = $divCategoriaPai.offset().top - $("#menu-principal").offset().top + $("#menu-principal").scrollTop();

        $divCategoriaPai.find(".titulo-submenu").fadeOut();
        $botaoSubmenu.removeClass("is-active")
        $this.closest(".sub-lista-item-block").hide();
        $this.closest(".lista-item-block").find("> li").show();
        $this.closest(".lista-item-block").removeAttr("style");

        if ($("#menu-principal").scrollTop() > posicaoCategoriaPai) {
            $("#menu-principal").scrollTop(posicaoCategoriaPai);
        }

        if (sessionStorage.submenusAbertos) {
            var codigosSalvos = sessionStorage.submenusAbertos.split(",");
            var codigoClicado = String($botaoSubmenu.data("codigo-submenu"));
            var indexCodigoClicado = codigosSalvos.indexOf(codigoClicado);

            if (indexCodigoClicado >= 0) {
                codigosSalvos.splice(indexCodigoClicado, 1);
            }

            sessionStorage.submenusAbertos = codigosSalvos.join(",");
        }
    });

    $("body").on("click", "#botao-trocar-usuario", function () {
        $("#form-trocausuario").submit();
    });

    //Troca de usuario administrador
    $("body").on("submit", "#form-trocausuario", function (e) {
        $("#erro-trocarusuario").hide();
        $("#erro-trocarusuario").parent().removeClass("has-error");

        $.post("/Intranet/TrocarUsuario", $("#form-trocausuario").serialize(), function (data) {
            if (data.valid) {
                window.location.href = "/unidade";
            }
            else {
                $("#erro-trocarusuario").parent().addClass("has-error");
                $("#erro-trocarusuario").show();
            }
        });

        e.preventDefault();
        return false;
    });

    $(".js-troca-menu").scroll(function () {
        sessionStorage.scrollTopSecaoMenu = $(this).scrollTop();
    });

    function selecionarUsuario(itemSelecionado) {
        $("#NomeUsuario").val(itemSelecionado.label);
        $("#CodigoUsuario").val(itemSelecionado.value);
        $("#erro-trocarusuario").hide();
        $("#erro-trocarusuario").parent().removeClass("has-error");

        if (itemSelecionado.foto) {
            $(".perfil-trocar-usuario").css("background-image", "url('/updown/intranet/usuario/" + itemSelecionado.foto + "')")
                                       .css("background-size", "cover")
                                       .css("width", "177")
                                       .css("height", "152")
                                       .removeClass("ion-ios-person-outline");
        }
        else {
            $(".perfil-trocar-usuario").removeAttr("style")
                                       .addClass("ion-ios-person-outline");
        }
    }

    $("#NomeUsuario").autocomplete({
        source: function (request, response) {
            $.post("/Intranet/ListarUsuarios", { input: request.term }, function (json) {
                response(json);
            });
        },
        select: function (e, ui) {
            e.preventDefault();
            selecionarUsuario(ui.item);
        },
        focus: function (e, ui) {
            e.preventDefault();
            selecionarUsuario(ui.item);
        },
        minlength: 0,
        autofocus: true
    });

    esconderAlerts();
});

function atualizarFavoritos() {
    // Identifica qual menu está visível
    var menuVisivel = $(".itens-menu.visivel").first();
    var htmlMenuPrincipal = menuVisivel.clone();

    if (menuVisivel.attr("id") === "itens-menu-principal") {
        // ===== TRATAMENTO PARA O MENU DESKTOP =====
        htmlMenuPrincipal.find(".titulo-submenu").remove();
        htmlMenuPrincipal.find(".fa-star-o").closest("li").remove();

        htmlMenuPrincipal.find(".sub-lista-item-block > li").each(function () {
            $(this).closest(".lista-item-block").prepend($(this));
        });

        htmlMenuPrincipal.find("li.submenu").remove();

        htmlMenuPrincipal.find(".lista-item-block").each(function () {
            if ($(this).children().length === 0) {
                $(this).closest(".item-block").remove();
            }
        });

    } else if (menuVisivel.attr("id") === "itens-menu-principal-lista") {
        // ===== TRATAMENTO PARA O MENU LISTA =====
        htmlMenuPrincipal.find(".fa-star-o").closest("li").remove();
        htmlMenuPrincipal.find("li.submenu").remove();

        htmlMenuPrincipal.find(".itens-do-grupo").each(function () {
            if ($(this).children().length === 0) {
                $(this).closest("li.grupo").remove();
            }
        });
    }

    // Remove estado ativo
    htmlMenuPrincipal.find(".f-active").removeClass("f-active");

    // Atualiza favoritos
    $("#itens-menu-favoritos").html(htmlMenuPrincipal);

    atualizarQuantidadeFavoritos();
}

function atualizarQuantidadeFavoritos() {
    var quantidadeFavoritos = $("#menu-favoritos").find(".fa-star").length - 1;

    if (quantidadeFavoritos > 0) {
        $("#quantidade-favoritos").html(" <span class='ion-ios-arrow-right'></span> " + quantidadeFavoritos + (quantidadeFavoritos == 1 ? " item" : " itens"));
        $("#texto-favoritos-menu-favoritos").hide();
    }
    else {
        $("#quantidade-favoritos").empty();
        $("#texto-favoritos-menu-favoritos").show();
    }
}

// Some com os alerts após 5000ms
function esconderAlerts() {
    setTimeout(function () {
        $('.alert').fadeOut('slow');
    }, 5000);
}

function mostrarMensagem(mensagem, mensagemConsole, icone, classe) {
    console.log(mensagemConsole);
    $("#alert-helper").html(
            "<div style='display:none;' class='alert alert-" + classe + " alert-dismissable erro-dashboard' style='z-index:9999999999;'>" +
                "<i class='fa fa-" + icone + "'></i>" +
                "<button aria-hidden='true' data-dismiss='alert' class='close' type='button'>×</button>" +
                 mensagem +
            "</div>");
    $("#alert-helper .alert").fadeIn("slow");
    esconderAlerts();
}

function MensagemErroPersonalizada(mensagemPadrao, mensagemConsole) {
    mostrarMensagem(mensagemPadrao, mensagemConsole, "ban", "danger");
};

function MensagemErro(mensagemConsole) {
    mostrarMensagem("Ops! Ocorreu um erro.", mensagemConsole, "ban", "danger");
};

function MensagemSucesso(mensagemPadrao, mensagemConsole) {
    mostrarMensagem(mensagemPadrao, mensagemConsole, "check", "success");
};

function CarregandoBotaoAjax(idBotao, htmlBotao, beforeSend) {
    $(idBotao).html(htmlBotao);
    if (beforeSend) {
        $(idBotao).attr("disabled", "disabled");
    }
    else {
        $(idBotao).removeAttr("disabled");
    }
};

function removerErrosForm(form) {
    form.validate().resetForm();

    // Remove validation summary
    form.find("[data-valmsg-summary=true]").removeClass("validation-summary-errors").addClass("validation-summary-valid").find("ul").empty();

    // Remove erros no form
    form.find('.field-validation-error').removeClass('field-validation-error').addClass('field-validation-valid');
    form.find('.input-validation-error').removeClass('input-validation-error').addClass('valid');
}


function AjaxPadrao(url_, metodo_, data_, sucesso_, erro_, opts) {
    var ajax = {
        url: url_,
        type: metodo_,
        data: data_,
        success: sucesso_,
        error: erro_,
    };
    if (opts !== undefined) {
        $.extend(ajax, opts);
    }
    return $.ajax(ajax);
}

