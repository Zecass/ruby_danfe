module RubyDanfe
  file = __FILE__
  file = File.readlink(file) if File.symlink?(file)
  dir = File.dirname(file)

  BASEDIR = File.expand_path(File.join(dir, '..'))
  ASSETSDIR = File.expand_path(File.join(dir, '..', 'assets'))

  class Document
    def initialize(opts = {})
      default_opts = {
        :page_size => 'A4',
        :page_layout => :portrait,
        :left_margin => 0,
        :right_margin => 0,
        :top_margin => 0,
        :botton_margin => 0
      }

      @document = Prawn::Document.new(default_opts.merge(opts))
      @document.font_families.update(
        "OpenSans" => {
          normal: { file: "#{RubyDanfe::ASSETSDIR}/OpenSans-Regular.ttf" },
          italic: { file: "#{RubyDanfe::ASSETSDIR}/OpenSans-Italic.ttf" },
          bold: { file: "#{RubyDanfe::ASSETSDIR}/OpenSans-Bold.ttf" },
          bold_italic: { file: "#{RubyDanfe::ASSETSDIR}/OpenSans-Bolditalic.ttf" }
        }
      )

      @document.font "OpenSans"
    end

    def method_missing(method_name, *args, &block)
      @document.send(method_name, *args, &block)
    end

    def respond_to_missing?(method_name, include_private = false)
      @document.respond_to?(method_name, include_private) || super
    end

    def ititle(h, w, x, y, title)
      self.text_box title, :size => 10, :at => [x.cm, Helper.invert(y.cm) - 2], :width => w.cm, :height => h.cm, :style => :bold
    end

    def ibarcode(h, w, x, y, info)
      info = info.gsub(/\D/, '')
      Barby::Code128C.new(info).annotate_pdf(self, :x => x.cm, :y => Helper.invert(y.cm), :width => w.cm, :height => h.cm) if info != ''
    end

    def iqrcode(x, y, info, size = nil)
      Barby::QrCode.new(info, :level => :q, :size => size).annotate_pdf(self, :x => x.cm, :y => Helper.invert(y.cm)) if info != ''
    end

    # Desenha um QR Code quadrado de lado `side` (cm) com o canto superior
    # esquerdo em (x, y).
    def iqrcode_fit(x, y, side, info)
      return if info.to_s.strip == ''
      qr = Barby::QrCode.new(info.strip, :level => :m)
      xdim = side.cm / qr.encoding.size
      qr.annotate_pdf(self, :x => x.cm, :y => Helper.invert((y + side).cm), :xdim => xdim, :ydim => xdim)
    end

    def irectangle(h, w, x, y)
      self.stroke_rectangle [x.cm, Helper.invert(y.cm)], w.cm, h.cm
    end

    def ibox(h, w, x, y, title = '', info = '', options = {})
      box [x.cm, Helper.invert(y.cm)], w.cm, h.cm, title, info, options
    end

    def idate(h, w, x, y, title = '', info = '', options = {})
      tt = info.gsub(/T.*/, '').split('-')
      ibox h, w, x, y, title, "#{tt[2]}/#{tt[1]}/#{tt[0]}", options
    end

    def box(at, w, h, title = '', info = '', options = {})
      options = {
        :align => :left,
        :size => 10,
        :style => nil,
        :valign => :top,
        :border => 1
      }.merge(options)
      # :compact => rótulo e conteúdo com respiro fixo em relação às bordas
      # (padding lateral de 3pt e 1,5pt na base), para caixas de ~0,75cm.
      compact = options[:compact]
      pad = compact ? 3 : 2
      title_top = 2
      info_top = title != '' ? (compact ? 10.5 : 14) : 4
      info_h = h - info_top - (compact ? 1.5 : 0)
      self.stroke_rectangle at, w, h if options[:border] == 1
      self.text_box title, :size => 6, :style => :italic, :at => [at[0] + pad, at[1] - title_top], :width => w - 2 * pad, :height => (compact ? 8.5 : 8) if title != ''
      self.text_box info, :size => options[:size], :at => [at[0] + pad, at[1] - info_top], :width => w - 2 * pad, :height => info_h, :align => options[:align], :style => options[:style], :valign => options[:valign], :overflow => (options[:overflow] || :truncate)
    end

    def inumeric(h, w, x, y, title = '', info = '', options = {})
      numeric [x.cm, Helper.invert(y.cm)], w.cm, h.cm, title, info, options
    end

    def numeric(at, w, h, title = '', info = '', options = {})
      options = {:decimals => 2}.merge(options)
      info = Helper.numerify(info, options[:decimals]) if info != ''
      box at, w, h, title, info, options.merge({:align => :right})
    end

    def itable(h, w, x, y, data, options = {}, &block)
      self.bounding_box [x.cm, Helper.invert(y.cm)], :width => w.cm, :height => h.cm do
        self.table data, options do |table|
          yield(table)
        end
      end
    end
  end
end
