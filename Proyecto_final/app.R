# =============================================================================
# Índice de calor y riesgo de estrés térmico ocupacional por cantón

# Aplicación shiny - Proyecto final PF-0953 Programación en R (2026-II)
# Autora: Daniela Moya Víquez
# =============================================================================

# Paquetes ---------------------------------------------------------------------

library(shiny)
library(bslib)
library(sf)
library(readr)
library(dplyr)
library(tidyr)
library(ggplot2)
library(plotly)
library(DT)
library(leaflet)
library(weathermetrics)


# Preparación de los datos (fuera del servidor, una sola vez) ------------------

# Capas del IGN (repositorio del curso), en CRTM05
url_curso <- "https://raw.githubusercontent.com/pf0953-programacionr/2026-ii/main/datos/"

cantones_crtm05   <- st_read(paste0(url_curso, "cantones.gpkg"), quiet = TRUE)
provincias_crtm05 <- st_read(paste0(url_curso, "provincias.gpkg"), quiet = TRUE)

# Delimitación al territorio continental (se omite la Isla del Coco)
rectangulo_continental <- st_bbox(
  c(xmin = -86.2, ymin = 7.9, xmax = -82.3, ymax = 11.3),
  crs = st_crs(4326)
) |>
  st_as_sfc() |>
  st_transform(st_crs(cantones_crtm05))

# Recorte, simplificación (en metros, CRTM05) y transformación a WGS84
cantones <- cantones_crtm05 |>
  select(provincia, canton) |>
  st_crop(rectangulo_continental) |>
  st_simplify(dTolerance = 100, preserveTopology = TRUE) |>
  st_transform(4326)

provincias <- provincias_crtm05 |>
  st_crop(rectangulo_continental) |>
  st_simplify(dTolerance = 100, preserveTopology = TRUE) |>
  st_transform(4326)

# Datos climáticos de WorldClim 2.1 por cantón (repositorio de la tarea 3)
url_clima <- "https://raw.githubusercontent.com/dani10movister-bot/tarea-03/refs/heads/main/clima_costa_rica_mensual.csv"
clima <- read_csv(url_clima, show_col_types = FALSE)

meses <- c("Ene", "Feb", "Mar", "Abr", "May", "Jun",
           "Jul", "Ago", "Sep", "Oct", "Nov", "Dic")

nombres_meses <- c(Ene = "Enero", Feb = "Febrero", Mar = "Marzo", Abr = "Abril",
                   May = "Mayo", Jun = "Junio", Jul = "Julio", Ago = "Agosto",
                   Sep = "Septiembre", Oct = "Octubre", Nov = "Noviembre", Dic = "Diciembre")

# Niveles de riesgo de la OSHA
niveles_osha <- c("Nivel I - Precaución", "Nivel II - Precaución extrema",
                  "Nivel III - Peligro", "Nivel IV - Peligro extremo")

colores_osha <- setNames(c("#9bc86e", "#fcf27c", "#eb7f35", "#e33224"), niveles_osha)

clasificar_osha <- function(ic) {
  cut(ic,
      breaks = c(-Inf, 32.8, 39.4, 46.1, Inf),
      labels = niveles_osha,
      right = FALSE)
}

# Índice de calor diurno (con temperatura máxima) por cantón y mes
datos_calor <- clima |>
  pivot_longer(
    cols = -c(provincia, canton),
    names_to = c(".value", "Mes"),
    names_sep = "_"
  ) |>
  filter(!is.na(Tmax), !is.na(Tmin), !is.na(Vap)) |>
  mutate(
    Mes = factor(Mes, levels = meses),
    T_Med = (Tmax + Tmin) / 2,
    es = 0.6108 * exp((17.27 * T_Med) / (T_Med + 237.3)),
    Humedad = pmin((Vap / es) * 100, 100),
    Indice_Calor = heat.index(t = Tmax, rh = Humedad,
                              temperature.metric = "celsius",
                              output.metric = "celsius", round = 1)
  )

# Indicadores por período: cada mes y el máximo anual (mes crítico)
indicadores_mes <- datos_calor |>
  transmute(provincia, canton, Periodo = as.character(Mes), Mes,
            Tmax, Humedad, Indice_Calor)

indicadores_maximo <- datos_calor |>
  group_by(provincia, canton) |>
  slice_max(Indice_Calor, n = 1, with_ties = FALSE) |>
  ungroup() |>
  transmute(provincia, canton, Periodo = "Máximo anual", Mes,
            Tmax, Humedad, Indice_Calor)

indicadores <- bind_rows(indicadores_maximo, indicadores_mes) |>
  mutate(Nivel_Riesgo = clasificar_osha(Indice_Calor))

# Unión tabular: la capa sf a la izquierda conserva la geometría
cantones_indicadores <- cantones |>
  left_join(indicadores, by = c("provincia", "canton"))

# Opciones de los controles, calculadas a partir de los datos
opciones_provincia <- c("Todas", sort(unique(cantones$provincia)))

meses_datos <- levels(droplevels(datos_calor$Mes))
opciones_periodo <- c(
  "Máximo anual (mes crítico)" = "Máximo anual",
  setNames(meses_datos, nombres_meses[meses_datos])
)

# Paleta del mapa
paleta_riesgo <- colorFactor(palette = unname(colores_osha), levels = niveles_osha)

# Formato de números y texto de las fuentes
fmt <- function(x, d = 1) formatC(x, format = "f", digits = d)

texto_fuentes <- paste(
  "Fuentes: WorldClim 2.1, climatología 1970-2000 (Fick y Hijmans, 2017);",
  "límites cantonales y provinciales del Instituto Geográfico Nacional (IGN, s. f.)."
)


# Interfaz de usuario ----------------------------------------------------------

ui <- page_sidebar(
  title = "Índice de calor y riesgo de estrés térmico ocupacional en Costa Rica",
  theme = bs_theme(version = 5, bootswatch = "flatly"),
  fillable = FALSE,

  sidebar = sidebar(
    width = 300,
    selectInput(
      inputId = "provincia",
      label = "Provincia",
      choices = opciones_provincia,
      selected = "Todas"
    ),
    selectInput(
      inputId = "periodo",
      label = "Período",
      choices = opciones_periodo,
      selected = "Máximo anual"
    ),
    checkboxGroupInput(
      inputId = "niveles",
      label = "Niveles de riesgo (OSHA)",
      choices = niveles_osha,
      selected = niveles_osha
    ),
    helpText(
      "El índice de calor se calcula con la temperatura máxima mensual,",
      "para representar la jornada laboral diurna. En «Máximo anual», cada",
      "cantón se muestra en su mes de mayor índice."
    ),
    helpText(texto_fuentes)
  ),

  layout_columns(
    fill = FALSE,
    value_box(
      title = "Cantones mostrados",
      value = textOutput("vb_cantones"),
      theme = "primary"
    ),
    value_box(
      title = "Índice de calor promedio",
      value = textOutput("vb_promedio"),
      theme = "warning"
    ),
    value_box(
      title = "Cantones en peligro (niveles III y IV)",
      value = textOutput("vb_peligro"),
      theme = "danger"
    ),
    value_box(
      title = "Índice de calor más alto",
      value = textOutput("vb_maximo"),
      p(textOutput("vb_maximo_canton", inline = TRUE)),
      theme = "secondary"
    )
  ),

  layout_columns(
    col_widths = c(7, 5),
    card(
      full_screen = TRUE,
      card_header("Nivel de riesgo de estrés térmico por cantón"),
      leafletOutput("mapa", height = 560),
      card_footer(texto_fuentes)
    ),
    card(
      full_screen = TRUE,
      card_header("Cantones con mayor índice de calor"),
      plotlyOutput("grafico_cantones", height = 560),
      card_footer(texto_fuentes)
    )
  ),

  card(
    full_screen = TRUE,
    card_header("Evolución mensual del índice de calor de los cantones seleccionados"),
    plotlyOutput("grafico_mensual", height = 380),
    card_footer(texto_fuentes)
  ),

  card(
    full_screen = TRUE,
    card_header("Índice de calor por cantón"),
    DTOutput("tabla"),
    card_footer(texto_fuentes)
  )
)


# Servidor ---------------------------------------------------------------------

server <- function(input, output, session) {

  # Expresión reactiva compartida por todas las salidas
  datos_filtrados <- reactive({
    filtrados <- cantones_indicadores |>
      filter(Periodo == input$periodo)

    if (input$provincia != "Todas") {
      filtrados <- filter(filtrados, provincia == input$provincia)
    }

    filtrados |>
      filter(Nivel_Riesgo %in% input$niveles)
  })

  # Mensaje para las combinaciones sin datos
  mensaje_sin_datos <- "No hay cantones con esta combinación de filtros."

  # Cajas de valor -------------------------------------------------------------

  output$vb_cantones <- renderText({
    nrow(datos_filtrados())
  })

  output$vb_promedio <- renderText({
    if (nrow(datos_filtrados()) == 0) return("Sin datos")
    paste(fmt(mean(datos_filtrados()$Indice_Calor)), "°C")
  })

  output$vb_peligro <- renderText({
    sum(datos_filtrados()$Nivel_Riesgo %in% niveles_osha[3:4])
  })

  output$vb_maximo <- renderText({
    if (nrow(datos_filtrados()) == 0) return("Sin datos")
    paste(fmt(max(datos_filtrados()$Indice_Calor)), "°C")
  })

  output$vb_maximo_canton <- renderText({
    if (nrow(datos_filtrados()) == 0) return("")
    fila <- datos_filtrados() |>
      st_drop_geometry() |>
      slice_max(Indice_Calor, n = 1, with_ties = FALSE)
    paste0(fila$canton, " (", fila$provincia, "), ", nombres_meses[as.character(fila$Mes)])
  })

  # Mapa -----------------------------------------------------------------------

  output$mapa <- renderLeaflet({
    datos <- datos_filtrados()
    validate(need(nrow(datos) > 0, mensaje_sin_datos))

    etiquetas <- paste0(
      "<strong>", datos$canton, "</strong> (", datos$provincia, ")<br>",
      "Índice de calor: ", fmt(datos$Indice_Calor), " °C<br>",
      "Mes: ", nombres_meses[as.character(datos$Mes)], "<br>",
      datos$Nivel_Riesgo
    ) |> lapply(htmltools::HTML)

    ventanas <- paste0(
      "<strong>", datos$canton, "</strong> (", datos$provincia, ")<br>",
      "Mes: ", nombres_meses[as.character(datos$Mes)], "<br>",
      "Temperatura máxima: ", fmt(datos$Tmax), " °C<br>",
      "Humedad relativa: ", fmt(datos$Humedad), " %<br>",
      "Índice de calor: ", fmt(datos$Indice_Calor), " °C<br>",
      "Nivel de riesgo: ", datos$Nivel_Riesgo
    )

    limites <- st_bbox(datos) |> as.numeric()

    leaflet() |>
      addProviderTiles(providers$OpenStreetMap, group = "OpenStreetMap") |>
      addProviderTiles(providers$CartoDB.Positron, group = "Carto Positron") |>
      addProviderTiles(providers$Esri.WorldImagery, group = "Esri Satélite") |>
      addPolygons(
        data = provincias,
        fill = FALSE,
        color = "black",
        weight = 1.5,
        group = "Provincias"
      ) |>
      addPolygons(
        data = datos,
        fillColor = ~paleta_riesgo(Nivel_Riesgo),
        fillOpacity = 0.8,
        color = "gray30",
        weight = 0.6,
        label = etiquetas,
        popup = ventanas,
        highlightOptions = highlightOptions(weight = 3, color = "white", bringToFront = TRUE),
        group = "Riesgo térmico"
      ) |>
      addLegend(
        position = "bottomright",
        pal = paleta_riesgo,
        values = niveles_osha,
        title = "Nivel de riesgo (OSHA)",
        opacity = 1
      ) |>
      addLayersControl(
        baseGroups = c("OpenStreetMap", "Carto Positron", "Esri Satélite"),
        overlayGroups = c("Riesgo térmico", "Provincias"),
        options = layersControlOptions(collapsed = FALSE)
      ) |>
      addScaleBar(position = "bottomleft", options = scaleBarOptions(imperial = FALSE)) |>
      fitBounds(limites[1], limites[2], limites[3], limites[4])
  })

  # Gráfico de barras: cantones con mayor índice ---------------------------------

  output$grafico_cantones <- renderPlotly({
    datos <- datos_filtrados() |> st_drop_geometry()
    validate(need(nrow(datos) > 0, mensaje_sin_datos))

    top <- datos |>
      arrange(desc(Indice_Calor)) |>
      head(15) |>
      mutate(canton = reorder(canton, Indice_Calor))

    grafico <- ggplot(top, aes(
      x = Indice_Calor,
      y = canton,
      fill = Nivel_Riesgo,
      text = paste0(
        "Cantón: ", canton, " (", provincia, ")",
        "<br>Mes: ", nombres_meses[as.character(Mes)],
        "<br>Índice de calor: ", fmt(Indice_Calor), " °C",
        "<br>Temperatura máxima: ", fmt(Tmax), " °C",
        "<br>Humedad relativa: ", fmt(Humedad), " %",
        "<br>", Nivel_Riesgo
      )
    )) +
      geom_col() +
      scale_fill_manual(values = colores_osha) +
      labs(
        title = "Cantones con mayor índice de calor (hasta 15)",
        x = "Índice de calor (°C)",
        y = NULL,
        fill = "Nivel de riesgo"
      ) +
      theme_minimal()

    ggplotly(grafico, tooltip = "text") |>
      layout(legend = list(orientation = "h", y = -0.15)) |>
      config(locale = "es", displaylogo = FALSE)
  })

  # Gráfico de líneas: evolución mensual ----------------------------------------

  output$grafico_mensual <- renderPlotly({
    seleccion <- datos_filtrados() |> st_drop_geometry()
    validate(need(nrow(seleccion) > 0, mensaje_sin_datos))

    mensual <- datos_calor |>
      semi_join(seleccion, by = c("provincia", "canton")) |>
      group_by(Mes) |>
      summarize(
        IC_Promedio   = mean(Indice_Calor),
        Tmax_Promedio = mean(Tmax),
        Hum_Promedio  = mean(Humedad),
        .groups = "drop"
      )

    grafico <- ggplot(mensual, aes(x = Mes, y = IC_Promedio, group = 1)) +
      # Umbrales OSHA: 32.8 (nivel II), 39.4 (nivel III) y 46.1 °C (nivel IV)
      geom_hline(yintercept = c(32.8, 39.4, 46.1), linetype = "dashed", color = "gray60") +
      geom_line(color = "firebrick", linewidth = 1) +
      geom_point(
        aes(text = paste0(
          "Mes: ", nombres_meses[as.character(Mes)],
          "<br>Índice de calor promedio: ", fmt(IC_Promedio), " °C",
          "<br>Temperatura máxima promedio: ", fmt(Tmax_Promedio), " °C",
          "<br>Humedad relativa promedio: ", fmt(Hum_Promedio), " %"
        )),
        color = "darkorange", size = 2.5
      ) +
      labs(
        title = paste("Promedio de", nrow(seleccion), "cantones"),
        x = "Mes",
        y = "Índice de calor (°C)"
      ) +
      theme_minimal()

    ggplotly(grafico, tooltip = "text") |>
      config(locale = "es", displaylogo = FALSE)
  })

  # Tabla ----------------------------------------------------------------------

  output$tabla <- renderDT({
    datos <- datos_filtrados() |> st_drop_geometry()
    validate(need(nrow(datos) > 0, mensaje_sin_datos))

    datos |>
      arrange(desc(Indice_Calor)) |>
      transmute(
        `Cantón` = canton,
        Provincia = provincia,
        Mes = nombres_meses[as.character(Mes)],
        `Temperatura máxima (°C)` = round(Tmax, 1),
        `Humedad relativa (%)` = round(Humedad, 1),
        `Índice de calor (°C)` = Indice_Calor,
        `Nivel de riesgo` = Nivel_Riesgo
      ) |>
      datatable(
        rownames = FALSE,
        options = list(
          pageLength = 10,
          language = list(url = "https://cdn.datatables.net/plug-ins/1.10.11/i18n/Spanish.json")
        )
      )
  })
}


# Aplicación ---------------------------------------------------------------------

shinyApp(ui = ui, server = server)
