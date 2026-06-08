$(function () {
    var innerHighlight = function (node, pat) {
        var skip = 0;
        if (node.nodeType == 3) {
            var pos = node.data.toUpperCase().indexOf(pat);
            pos -= (node.data.substr(0, pos).toUpperCase().length - node.data.substr(0, pos).length);
            if (pos >= 0) {
                var spannode = document.createElement('span');
                spannode.style.backgroundColor = '#707070';
                spannode.style.color = '#fff';
                var middlebit = node.splitText(pos);
                var endbit = middlebit.splitText(pat.length);
                var middleclone = middlebit.cloneNode(true);
                spannode.appendChild(middleclone);
                middlebit.parentNode.replaceChild(spannode, middlebit);
                skip = 1;
            }
        }
        else if (node.nodeType == 1 && node.childNodes && !/(script|style)/i.test(node.tagName)) {
            for (var i = 0; i < node.childNodes.length; ++i) {
                i += innerHighlight(node.childNodes[i], pat);
            }
        }
        return skip;
    }

    jQuery.fn.highlight = function (pat) {
        return this.length && pat && pat.length ? this.each(function () {
            innerHighlight(this, pat.toUpperCase());
        }) : this;
    };

    $('button#btn-pesquisar-sistemas').on('click', function () {
        var sistema = $('input#txt-pesquisa-sistema').val();
        if (sistema === '') {
            return false;
        }
        $.ajax({
            url: '/Pesquisa/PesquisaSistema',
            dataType: 'html',
            type: 'get',
            data: {
                'sistema': sistema
            },
            success: function (html) {
                $('div#resultado-pesquisa-sistema').html(html);
            }
        }).done(function () {
            var pesquisa = $('#filtro-pesquisa-texto').text().toUpperCase();
            $('.dummy-media-object h3').highlight(pesquisa);
        });
        return false;
    });

    $('body').on('click', 'a.lista-unidade', function () {
        var unidade = $(this).attr('data-unidade');
        var $form = $('form#frm-unidade-pesquisa');
        $form.find('input#codigo-unidade-pesquisa').val(unidade);
        $form.submit();
    });
});