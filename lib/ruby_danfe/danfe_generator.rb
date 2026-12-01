# coding: utf-8
#
# DANFE (NF-e modelo 55), leiaute retrato conforme a NT 2026.010
# (DANFE Reforma Tributária – IBS/CBS/IS).
module RubyDanfe
  class DanfeGenerator
    LEFT = 0.25
    WIDTH = 20.57
    TITLE_H = 0.42
    ROW_H = 0.75

    # Fim do cabeçalho repetido em todas as folhas (canhoto + emitente)
    HEADER_BOTTOM = 9.01
    # Início do quadro "Dados Adicionais" (repetido em todas as folhas)
    ADICIONAIS_Y = 25.91
    PRODUTOS_BOTTOM = 25.86
    PRODUTOS_HEADER_H = 0.75

    PRODUTOS_COLUMNS = [
      ["DESCRIÇÃO DO PRODUTO / SERVIÇO", 4.90],
      ["CST /\nCFOP", 1.30],
      ["QTD / UN", 1.40],
      ["VLR UNIT", 1.50],
      ["VLR TOTAL", 1.50],
      ["BASES DE CÁLCULO", 2.70],
      ["ALÍQUOTAS", 3.10],
      ["VALOR DOS TRIBUTOS", 4.17]
    ]

    CRT = {
      '1' => '1 - SIMPLES NACIONAL',
      '2' => '2 - SIMPLES NACIONAL - EXCESSO DE SUBLIMITE',
      '3' => '3 - REGIME NORMAL',
      '4' => '4 - SIMPLES NACIONAL - MEI'
    }

    def initialize(xml)
      @xml = xml
      @pdf = Document.new
      @vol = 0
    end

    def generatePDF
      collect_volumes

      @pdf.repeat :all do
        render_canhoto
        render_emitente
        render_dados_adicionais_box
      end

      @y = HEADER_BOTTOM
      render_destinatario
      render_faturas
      render_totais_da_nota
      render_totais_icms_ipi
      render_totais_ibs_cbs_is
      render_calculo_do_issqn
      render_transportadora_e_volumes
      @produtos_y = @y

      @pdf.repeat :all, dynamic: true do
        render_cabecalho_dos_produtos(@pdf.page_number)
      end

      render_dados_adicionais

      @pdf.go_to_page(1)
      render_produtos

      @pdf.page_count.times do |i|
        @pdf.go_to_page(i + 1)
        @pdf.ibox 0.40, 3.08, 6.71, 5.66, '',
          "FOLHA #{i + 1} de #{@pdf.page_count}", {:size => 8, :align => :center, :valign => :center, :border => 0, :style => :bold}
      end

      @pdf
    end

    private

    # ---------------------------------------------------------------- helpers

    def present?(path)
      !@xml[path].strip.empty?
    end

    def any_positive?(*paths)
      paths.any? { |p| @xml[p].to_f != 0 }
    end

    # Valor monetário do XML; vazio quando a tag não existe (NT 4.4).
    def money(path, decimals = 2)
      Helper.numerify(@xml[path], decimals)
    end

    def det_money(det, path)
      Helper.numerify(det.css(path).text)
    end

    def title(text, x = LEFT, w = 10.00)
      small_title(text, x, @y, w)
      @y += TITLE_H
    end

    def small_title(text, x, y, w = 10.00)
      @pdf.text_box text, :size => 8, :style => :bold, :at => [x.cm, Helper.invert(y.cm) - 3], :width => w.cm, :height => TITLE_H.cm - 3, :overflow => :shrink_to_fit
    end

    # Desenha uma linha de caixas compactas ocupando a largura total.
    # fields: [[rótulo, valor, opções]], larguras proporcionais (padrão: iguais)
    def row(fields, widths = nil)
      widths ||= Array.new(fields.size, WIDTH / fields.size)
      x = LEFT
      fields.each_with_index do |(label, value, opts), i|
        opts = {:compact => true, :size => 7, :overflow => :shrink_to_fit}.merge(opts || {})
        @pdf.ibox ROW_H, widths[i], x, @y, label, value.to_s, opts
        x += widths[i]
      end
      @y += ROW_H
    end

    # Caixas de 0,85cm do cabeçalho: fonte 9 para não encostar na borda
    def header_box
      {:compact => true, :size => 9, :overflow => :shrink_to_fit}
    end

    def right
      {:align => :right}
    end

    # --------------------------------------------------- cabeçalho (repetido)

    def render_canhoto
      @pdf.ibox 0.85, 16.10, 0.25, 0.42, "RECEBEMOS DE " + @xml['emit/xNome'] + " OS PRODUTOS/SERVIÇOS CONSTANTES DA NOTA FISCAL ELETRÔNICA INDICADA AO LADO"
      @pdf.ibox 0.85, 4.10, 0.25, 1.27, "DATA DE RECEBIMENTO"
      @pdf.ibox 0.85, 12.00, 4.35, 1.27, "IDENTIFICAÇÃO E ASSINATURA DO RECEBEDOR"

      @pdf.ibox 1.70, 4.50, 16.35, 0.42, '',
        "NF-e\n" +
        "N°. " + @xml['ide/nNF'] + "\n" +
        "SÉRIE " + @xml['ide/serie'], {:align => :center, :valign => :center}
    end

    def render_emitente
      @pdf.ibox 3.92, 6.46, 0.25, 2.54, '',
        @xml['emit/xNome'] + "\n" +
        @xml['enderEmit/xLgr'] + ", " + @xml['enderEmit/nro'] + "\n" +
        @xml['enderEmit/xBairro'] + " - " + @xml['enderEmit/CEP'] + "\n" +
        @xml['enderEmit/xMun'] + "/" + @xml['enderEmit/UF'] + "\n" +
        @xml['enderEmit/fone'] + " " + @xml['enderEmit/email'], {:align => :center, :valign => :center}

      @pdf.ibox 3.92, 3.08, 6.71, 2.54

      @pdf.ibox 0.60, 3.08, 6.71, 2.54, '', "DANFE", {:size => 12, :align => :center, :border => 0, :style => :bold}
      @pdf.ibox 0.70, 3.08, 6.71, 3.10, '', "DOCUMENTO AUXILIAR DA NOTA FISCAL ELETRÔNICA", {:size => 7, :align => :center, :border => 0}
      @pdf.ibox 0.70, 2.10, 6.81, 3.85, '', "0 - ENTRADA\n1 - SAÍDA", {:size => 7, :border => 0, :valign => :center}
      @pdf.ibox 0.60, 0.60, 8.95, 3.90, '', @xml['ide/tpNF'], {:size => 10, :align => :center, :valign => :center, :style => :bold}

      @pdf.ibox 1.00, 3.08, 6.71, 4.66, '',
        "N°. " + @xml['ide/nNF'] + "\n" +
        "SÉRIE " + @xml['ide/serie'], {:size => 8, :align => :center, :valign => :center, :border => 0, :style => :bold}

      @pdf.ibox 2.20, 11.02, 9.79, 2.54
      @pdf.ibarcode 1.50, 8.00, 10.4010, 4.44, @xml['chNFe']
      @pdf.ibox 0.85, 11.02, 9.79, 4.74, "CHAVE DE ACESSO", @xml['chNFe'].gsub(/\D/, '').gsub(/(\d)(?=(\d\d\d\d)+(?!\d))/, "\\1 "), header_box.merge(:style => :bold, :align => :center)
      @pdf.ibox 0.85, 11.02, 9.79, 5.60 , '', "Consulte a autenticidade no portal nacional da NF-e www.nfe.fazenda.gov.br/portal ou no site da SEFAZ autorizadora", {:align => :center, :size => 8}
      @pdf.ibox 0.85, 10.54, 0.25, 6.46, "NATUREZA DA OPERAÇÃO", @xml['ide/natOp'], header_box
      @pdf.ibox 0.85, 10.02, 10.79, 6.46, "PROTOCOLO DE AUTORIZAÇÃO DE USO", @xml['infProt/nProt'] + ' ' + Helper.format_datetime(@xml['infProt/dhRecbto']), header_box.merge(:align => :center)
      @pdf.ibox 0.85, 6.86, 0.25, 7.31, "INSCRIÇÃO ESTADUAL", @xml['emit/IE'], header_box
      @pdf.ibox 0.85, 6.86, 7.11, 7.31, "INSCRIÇÃO ESTADUAL DO SUBSTITUTO TRIBUTÁRIO", @xml['emit/IEST'], header_box
      @pdf.ibox 0.85, 6.84, 13.97, 7.31, "CNPJ / CPF", (present?('emit/CNPJ') ? @xml['emit/CNPJ'] : @xml['emit/CPF']), header_box

      # NT 2026.010 item 4.2
      @pdf.ibox 0.85, 9.54, 0.25, 8.16, "CÓDIGO DO REGIME TRIBUTÁRIO", (CRT[@xml['emit/CRT']] || @xml['emit/CRT']), header_box
      # Campo reservado: não imprimir conteúdo até a definição da tag (NT 4.4)
      @pdf.ibox 0.85, 11.03, 9.79, 8.16, "TIPO DE REGIME DE APURAÇÃO DO IBS E DA CBS"
    end

    # ------------------------------------------------------------ folha 1

    def render_destinatario
      title "DESTINATÁRIO / REMETENTE"

      documento =
        if present?('dest/CNPJ') then @xml['dest/CNPJ']
        elsif present?('dest/CPF') then @xml['dest/CPF']
        else @xml['dest/idEstrangeiro']
        end
      data_emissao = present?('ide/dEmi') ? Helper.format_date(@xml['ide/dEmi']) : Helper.format_date(@xml['ide/dhEmi'])
      data_saida = present?('ide/dSaiEnt') ? Helper.format_date(@xml['ide/dSaiEnt']) : Helper.format_date(@xml['ide/dhSaiEnt'])
      hora_saida = present?('ide/hSaiEnt') ? Helper.format_time(@xml['ide/hSaiEnt']) : Helper.extract_time_from_date(@xml['ide/dhSaiEnt'])

      row [
        ["NOME / RAZÃO SOCIAL", @xml['dest/xNome']],
        ["CNPJ / CPF", documento],
        ["DATA DE EMISSÃO", data_emissao, right]
      ], [12.32, 5.33, 2.92]
      row [
        ["ENDEREÇO", @xml['enderDest/xLgr'] + " " + @xml['enderDest/nro']],
        ["BAIRRO / DISTRITO", @xml['enderDest/xBairro']],
        ["CEP", @xml['enderDest/CEP']],
        ["DATA DE ENTRADA / SAÍDA", data_saida, right]
      ], [10.16, 4.83, 2.66, 2.92]
      row [
        ["MUNICÍPIO", @xml['enderDest/xMun']],
        ["FONE / FAX", @xml['enderDest/fone']],
        ["UF", @xml['enderDest/UF']],
        ["INSCRIÇÃO ESTADUAL", @xml['dest/IE']],
        ["HORA DE SAÍDA", hora_saida, right]
      ], [7.11, 4.06, 1.14, 5.34, 2.92]
    end

    # Quadro suprimido quando não há duplicatas (NT 4.4)
    def render_faturas
      dups = @xml.collect('xmlns', 'dup') do |det|
        venc = det.css('dVenc').text
        venc = venc[8, 2] + '/' + venc[5, 2] + '/' + venc[0, 4] if venc.size >= 10
        [det.css('nDup').text, venc, Helper.numerify(det.css('vDup').text)]
      end
      return if dups.empty?

      title "FATURA / DUPLICATAS"
      dups.each_slice(3) do |slice|
        fields = []
        slice.each do |n, venc, valor|
          fields << ["FATURA/DUPLICATA", n] << ["VENCIMENTO", venc] << ["VALOR", valor, right]
        end
        fields << ['', ''] while fields.size < 9
        row fields
      end
    end

    def render_totais_da_nota
      title "TOTAL DOS PRODUTOS E TOTAL DA NOTA"
      row [
        ["VALOR TOTAL DOS PRODUTOS", money('ICMSTot/vProd'), right],
        ["VALOR DO FRETE", money('ICMSTot/vFrete'), right],
        ["VALOR DO SEGURO", money('ICMSTot/vSeg'), right],
        ["DESCONTO", money('ICMSTot/vDesc'), right],
        ["OUTRAS DESPESAS ACESSÓRIAS", money('ICMSTot/vOutro'), right],
        ["VALOR TOTAL DA NOTA", money('ICMSTot/vNF'), right.merge(:style => :bold)]
      ]
    end

    def render_totais_icms_ipi
      title "TOTAL DO ICMS / IPI"
      vipi = (@xml['ICMSTot/vIPI'].to_f + @xml['ICMSTot/vIPIDevol'].to_f).to_s
      row [
        ["BASE DE CÁLCULO DO ICMS", money('ICMSTot/vBC'), right],
        ["VALOR DO ICMS", money('ICMSTot/vICMS'), right],
        ["BASE DE CÁLCULO DO ICMS ST", money('ICMSTot/vBCST'), right],
        ["VALOR DO ICMS ST", money('ICMSTot/vST'), right],
        ["VALOR DO IPI", Helper.numerify(vipi), right]
      ]

      # Campos de exibição condicionada (NT 4.4)
      if any_positive?('ICMSTot/vFCP', 'ICMSTot/vFCPST', 'ICMSTot/vICMSUFDest', 'ICMSTot/vFCPUFDest')
        row [
          ["VALOR DO FCP", money('ICMSTot/vFCP'), right],
          ["VALOR DO FCP RETIDO POR ST", money('ICMSTot/vFCPST'), right],
          ["VALOR DO DIFAL NA UF DE DESTINO", money('ICMSTot/vICMSUFDest'), right],
          ["VALOR DO FCP NA UF DE DESTINO", money('ICMSTot/vFCPUFDest'), right]
        ]
      end

      if any_positive?('ICMSTot/qBCMono', 'ICMSTot/vICMSMono', 'ICMSTot/qBCMonoReten', 'ICMSTot/vICMSMonoReten')
        # qBCMono/qBCMonoReten são bases quantitativas (não monetárias)
        row [
          ["BC DO ICMS MONOFÁSICO", Helper.numerify(@xml['ICMSTot/qBCMono'], 4), right],
          ["VALOR DO ICMS MONOFÁSICO", money('ICMSTot/vICMSMono'), right],
          ["BC DO ICMS MONOFÁSICO POR RETENÇÃO", Helper.numerify(@xml['ICMSTot/qBCMonoReten'], 4), right],
          ["VALOR DO ICMS MONOFÁSICO POR RETENÇÃO", money('ICMSTot/vICMSMonoReten'), right]
        ]
      end
    end

    # NT 2026.010 item 4.1
    def render_totais_ibs_cbs_is
      return unless present?('total/IBSCBSTot') || present?('total/ISTot')

      title "TOTAL DO IBS / CBS / IS"
      row [
        ["VALOR DA CBS", money('IBSCBSTot/gCBS/vCBS'), right],
        ["VALOR DO IBS UF", money('IBSCBSTot/gIBS/gIBSUF/vIBSUF'), right],
        ["VALOR DO IBS MUNICÍPIO", money('IBSCBSTot/gIBS/gIBSMun/vIBSMun'), right],
        ["VALOR DO IMPOSTO SELETIVO", money('ISTot/vIS'), right]
      ]

      # Exibir quando informado o grupo de monofasia (gMono – W57)
      if present?('IBSCBSTot/gMono')
        row [
          ["VALOR DO IBS MONOFÁSICO", money('IBSCBSTot/gMono/vIBSMono'), right],
          ["VALOR DA CBS MONOFÁSICA", money('IBSCBSTot/gMono/vCBSMono'), right],
          ["VALOR DO IBS MONOFÁSICO POR RETENÇÃO", money('IBSCBSTot/gMono/vIBSMonoReten'), right],
          ["VALOR DA CBS MONOFÁSICA POR RETENÇÃO", money('IBSCBSTot/gMono/vCBSMonoReten'), right]
        ]
      end
    end

    # Quadro suprimido quando o ISSQN não se aplica (NT 4.4)
    def render_calculo_do_issqn
      v_serv = present?('total/vServ') ? @xml['total/vServ'] : @xml['ISSQNtot/vServ']
      v_bc = present?('total/vBCISS') ? @xml['total/vBCISS'] : @xml['ISSQNtot/vBC']
      v_iss = present?('total/ISSTot') ? @xml['total/ISSTot'] : @xml['ISSQNtot/vISS']
      return unless [v_serv, v_bc, v_iss].any? { |v| v.to_f != 0 }

      title "CÁLCULO DO ISSQN"
      row [
        ["INSCRIÇÃO MUNICIPAL", @xml['emit/IM']],
        ["VALOR TOTAL DOS SERVIÇOS", Helper.numerify(v_serv), right],
        ["BASE DE CÁLCULO DO ISSQN", Helper.numerify(v_bc), right],
        ["VALOR DO ISSQN", Helper.numerify(v_iss), right]
      ]
    end

    def collect_volumes
      @vol = 0
      @quantidade = 0
      @peso_bruto = 0
      @peso_liquido = 0
      @especie = nil
      @marca = nil

      @xml.collect('xmlns', 'vol') do |det|
        @vol += 1
        @quantidade += det.css('qVol').text.to_f
        @peso_bruto += det.css('pesoB').text.to_f
        @peso_liquido += det.css('pesoL').text.to_f

        @especie ||= det.css('esp').text
        @marca ||= det.css('marca').text
      end
    end

    # Quadro suprimido quando não há dados de transporte/volumes (NT 4.4)
    def render_transportadora_e_volumes
      return unless present?('transp/transporta') || present?('transp/veicTransp') || @vol > 0

      title "TRANSPORTADOR / VOLUMES TRANSPORTADOS"
      documento = present?('transporta/CNPJ') ? @xml['transporta/CNPJ'] : @xml['transporta/CPF']
      row [
        ["RAZÃO SOCIAL", @xml['transporta/xNome']],
        ["FRETE POR CONTA", descricao_modalidade_frete(@xml['transp/modFrete'])],
        ["CÓDIGO ANTT", @xml['veicTransp/RNTC']],
        ["PLACA DO VEÍCULO", @xml['veicTransp/placa']],
        ["UF", @xml['veicTransp/UF']],
        ["CNPJ / CPF", documento]
      ], [7.42, 3.40, 2.20, 2.40, 0.90, 4.25]
      row [
        ["ENDEREÇO", @xml['transporta/xEnder']],
        ["MUNICÍPIO", @xml['transporta/xMun']],
        ["UF", @xml['transporta/UF']],
        ["INSCRIÇÃO ESTADUAL", @xml['transporta/IE']]
      ], [9.02, 6.40, 0.90, 4.25]

      if @vol == 0
        row [["QUANTIDADE", ''], ["ESPÉCIE", ''], ["MARCA", ''], ["NUMERAÇÃO", ''], ["PESO BRUTO", ''], ["PESO LÍQUIDO", '']]
      else
        qtd = (@quantidade.round == @quantidade ? @quantidade.to_i : @quantidade).to_s
        row [
          ["QUANTIDADE", qtd],
          ["ESPÉCIE", @especie],
          ["MARCA", @marca],
          ["NUMERAÇÃO", @vol == 1 ? @xml['vol/nVol'] : ''],
          ["PESO BRUTO", Helper.numerify(@peso_bruto.to_s, 3), right],
          ["PESO LÍQUIDO", Helper.numerify(@peso_liquido.to_s, 3), right]
        ]
      end
    end

    # ------------------------------------------------------------ produtos

    def produtos_top(page_number)
      page_number == 1 ? @produtos_y : HEADER_BOTTOM
    end

    def render_cabecalho_dos_produtos(page_number)
      y = produtos_top(page_number)
      small_title "DADOS DOS PRODUTOS / SERVIÇOS", LEFT, y
      y += TITLE_H

      x = LEFT
      PRODUTOS_COLUMNS.each do |label, w|
        @pdf.ibox PRODUTOS_HEADER_H, w, x, y, '', label, {:size => 6, :style => :bold, :align => :center, :valign => :center}
        @pdf.ibox PRODUTOS_BOTTOM - y - PRODUTOS_HEADER_H, w, x, y + PRODUTOS_HEADER_H
        x += w
      end
    end

    def render_produtos
      first_top = produtos_top(1) + TITLE_H + PRODUTOS_HEADER_H
      next_top = produtos_top(2) + TITLE_H + PRODUTOS_HEADER_H
      pdf = @pdf

      @pdf.font_size(6) do
        @pdf.bounding_box [LEFT.cm, Helper.invert(first_top.cm)], :width => WIDTH.cm, :height => (PRODUTOS_BOTTOM - first_top).cm do
          # Nas folhas seguintes o quadro de produtos começa logo após o
          # cabeçalho repetido, aproveitando o espaço dos quadros da folha 1.
          box = @pdf.bounds
          abs_top = box.absolute_top - (next_top - first_top).cm
          abs_height = (PRODUTOS_BOTTOM - next_top).cm
          box.define_singleton_method(:move_past_bottom) do
            super()
            @y = abs_top
            @height = abs_height
            pdf.y = abs_top
          end

          data = @xml.collect('xmlns', 'det') { |det| produto_row(det) }
          next if data.empty?

          @pdf.table data,
            :column_widths => PRODUTOS_COLUMNS.map { |_, w| w.cm },
            :cell_style => {:padding => [2, 3], :border_width => 0.5, :borders => [:top]} do |table|
            table.column(1).style(:align => :left)
            table.column(2..4).style(:align => :right)
          end
        end
      end
    end

    def produto_row(det)
      classificacao = ["[CÓD #{det.css('prod/cProd').text}]", "[NCM #{det.css('prod/NCM').text}]"]
      ctrib = det.css('IBSCBS/cClassTrib').text
      classificacao << "[cClassTrib #{ctrib}]" unless ctrib.empty?

      [
        Descricao.generate(det) + "\n" + classificacao.join(' '),
        "CST #{Cst.to_danfe(det)}\nCFOP #{det.css('prod/CFOP').text}",
        Helper.format_quantity(det.css('prod/qCom').text) + "\n" + det.css('prod/uCom').text,
        Helper.numerify(det.css('prod/vUnCom').text),
        Helper.numerify(det.css('prod/vProd').text),
        tributos_table([
          ["ICMS", det_money(det, 'ICMS/*/vBC')],
          ["IBS / CBS", det_money(det, 'IBSCBS/gIBSCBS/vBC')],
          ["IS", det_money(det, 'imposto/IS/vBCIS')],
          ["IPI", det_money(det, 'IPI/*/vBC')]
        ], [0.85, 1.77], 2.70),
        tributos_table([
          ["ICMS", Helper.format_percent(det.css('ICMS/*/pICMS').text), "CBS", aliquota(det, 'gCBS', 'pCBS')],
          ["IBS UF", aliquota(det, 'gIBSUF', 'pIBSUF'), "IPI", Helper.format_percent(det.css('IPI/*/pIPI').text)],
          ["IBS MUN", aliquota(det, 'gIBSMun', 'pIBSMun'), "IS", Helper.format_percent(det.css('imposto/IS/pIS').text)]
        ], [0.85, 0.78, 0.60, 0.79], 3.10),
        tributos_table([
          ["ICMS", det_money(det, 'ICMS/*/vICMS'), "CBS", det_money(det, 'IBSCBS/gIBSCBS/gCBS/vCBS')],
          ["IBS UF", det_money(det, 'IBSCBS/gIBSCBS/gIBSUF/vIBSUF'), "IPI", det_money(det, 'IPI/*/vIPI')],
          ["IBS MUN", det_money(det, 'IBSCBS/gIBSCBS/gIBSMun/vIBSMun'), "IS", det_money(det, 'imposto/IS/vIS')]
        ], [0.85, 1.30, 0.55, 1.39], 4.17)
      ]
    end

    # Alíquota efetiva (pAliqEfet) quando o grupo gRed é informado; senão a
    # alíquota vigente (NT 2026.010 item 4.3).
    def aliquota(det, grupo, campo)
      g = det.css("IBSCBS/gIBSCBS/#{grupo}").first
      return '' unless g
      efetiva = g.css('gRed/pAliqEfet').text
      Helper.format_percent(efetiva.empty? ? g.css(campo).text : efetiva)
    end

    # Sub-tabela "rótulo ...... valor" usada nas colunas de tributos.
    # widths são proporções; a sub-tabela ocupa a coluna menos o padding
    # lateral (3pt de cada lado) da célula externa.
    def tributos_table(rows, widths, column_width)
      available = column_width.cm - 6
      total = widths.inject(:+)
      @pdf.make_table rows,
        :column_widths => widths.map { |w| available * w / total },
        :cell_style => {:size => 5, :padding => [0.5, 0.5], :borders => []} do |t|
        (0...widths.size).each do |c|
          t.column(c).style(:align => c.odd? ? :right : :left)
        end
        # separa visualmente os pares "ICMS x% | CBS y%"
        t.column(2).style(:padding => [0.5, 0.5, 0.5, 3]) if widths.size > 2
      end
    end

    # ---------------------------------------------------- dados adicionais

    def qrcode?
      present?('infNFeSupl/qrCode')
    end

    def render_dados_adicionais_box
      small_title "DADOS ADICIONAIS", LEFT, ADICIONAIS_Y

      if qrcode?
        @pdf.ibox 3.07, 10.00, 0.25, 26.33, "INFORMAÇÕES COMPLEMENTARES", '', {:size => 8, :valign => :top}
        @pdf.ibox 3.07, 6.25, 10.25, 26.33, "RESERVADO AO FISCO"
        small_title "QR CODE", 16.50, ADICIONAIS_Y, 4.32
        @pdf.ibox 3.07, 4.32, 16.50, 26.33
        @pdf.iqrcode_fit 17.26, 26.47, 2.80, @xml['infNFeSupl/qrCode']
      else
        @pdf.ibox 3.07, 12.93, 0.25, 26.33, "INFORMAÇÕES COMPLEMENTARES", '', {:size => 8, :valign => :top}
        @pdf.ibox 3.07, 7.64, 13.18, 26.33, "RESERVADO AO FISCO"
      end
    end

    def render_dados_adicionais
      info_adicional = ""

      if @vol > 1
        info_adicional += "TRANSPORTADOR/VOLUMES TRANSPORTADOS\n"

        info_adicional += @xml.inject 'xmlns', 'vol', "" do |info, det|
          info +
            "QUANT.: #{det.css('qVol').text}   " +
            "ESPÉCIE: #{det.css('esp').text}   " +
            "MARCA: #{det.css('marca').text}   " +
            "PESO B.: #{det.css('pesoB').text}   " +
            "PESO LÍQ.: #{det.css('pesoL').text}\n"
        end

        info_adicional += "\nOUTRAS INFORMAÇÕES: "
      end

      info_adicional += @xml['infAdic/infCpl']

      if present?('entrega')
        info_adicional += " LOCAL DA ENTREGA: " +
          @xml['entrega/xLgr'] + " " +
          @xml['entrega/nro'] + " " +
          "Bairro/Distrito: " + @xml['entrega/xBairro'] + " " +
          "Municipio: " + @xml['entrega/xMun'] + " " +
          "UF: " + @xml['entrega/UF'] + " " +
          "País: Brasil"
      end

      if @xml['infAdic/infAdFisco'] != ""
        info_adicional += "\n#{@xml['infAdic/infAdFisco']}"
      end

      if numero_do_pedido != ""
        info_adicional += " PEDIDO: " + numero_do_pedido
      end

      if nfe_referenciada != ""
        info_adicional += " NFe referenciada(s): " + nfe_referenciada
      end

      width = qrcode? ? 9.80 : 12.70
      @pdf.bounding_box [(0.33).cm, Helper.invert(26.78.cm)], height: 2.55.cm, width: width.cm do
        @pdf.font_size 6
        @pdf.text_box info_adicional, align: :justify, overflow: :shrink_to_fit
      end
    end

    def descricao_modalidade_frete(modalidade)
      case modalidade
      when '1'
        "1 - Destinatário (FOB)"
      when '2'
        "2 - Terceiros"
      when '3'
        "3 - Remetente (Transp. Próprio)"
      when '4'
        "4 - Destinatário (Transp. Próprio)"
      when '9'
        "9 - Sem frete"
      else
        "0 - Remetente (CIF)"
      end
    end

    def numero_do_pedido
      @xml.collect('xmlns', 'det')  { |det|
        @xPed = det.css('prod/xPed').text
      }

      if @xPed != ""
        @xPed
      else
        @xml['compra/xPed']
      end
    end

    def nfe_referenciada
      nfe_referenciada = ""
      @xml.collect('xmlns', 'NFref') { |nfref|
        nfe_referenciada += nfref.css('refNFe').text + "; "
      }

      nfe_referenciada
    end
  end
end
